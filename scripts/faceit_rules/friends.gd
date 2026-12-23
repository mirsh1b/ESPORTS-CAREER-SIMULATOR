extends "res://scripts/faceit_rules/common.gd"

const Social = preload("res://scripts/faceit_rules/social.gd")

static func friend_interest(c: Dictionary,id: String) -> float:
	var s := Social.social(c)
	if not Social._friend_reason(c,s,id).is_empty():
		return 0.0
	return Social._interest(c,s,id)

static func impression_label(c: Dictionary,id: String) -> String:
	var s := Social.social(c)
	var m: Dictionary = s["impressions"].get(id,{})
	var value := Social._memory(c,s,id)
	if value >= 0.20 and not m.is_empty():
		return str(m.get("reason","MADE A GOOD IMPRESSION"))
	if value <= -0.25:
		return "BAD MATCH IMPRESSION"
	var played := int(s["shared_matches"].get(id,{}).get("played",0))
	if played > 0:
		return "REMEMBERS YOUR GAMES"
	if int(s["rivals"].get(id,{}).get("played",0)) > 0:
		return "RECOGNIZES YOU FROM A MATCH"
	if int(s.get("dm_encounters",{}).get(id,{}).get("days",0))>=2:
		return "RESPECTS YOU AS AN OPPONENT"
	return "DOES NOT KNOW YOU YET"

# Read actual round events once; scoreboard totals are normalized by rounds.
static func match_impression(c: Dictionary,result: Dictionary) -> Dictionary:
	var board: Array = result.get("scoreboard",[])
	var row: Dictionary = {}
	var own_index := 0
	for i in range(board.size()):
		if str(board[i].get("id","")) == "you":
			row = board[i]
			own_index = i
			break
	var lobby: Dictionary = result.get("lobby",{})
	var rating := float(result.get("player_rating",row.get("rating",1.0)))
	var rounds := maxf(1.0,float(result.get("rounds",[]).size()))
	var trades := 0
	var clutches := 0
	var opens := 0
	var duel_wins := {}
	for round_entry in result.get("rounds",[]):
		var first_kill := true
		for e in round_entry.get("events",[]):
			var kind := str(e.get("type",""))
			var actor := int(e.get("actor",-1))
			if kind == "kill":
				if actor == own_index:
					opens += int(first_kill)
					trades += int(bool(e.get("trade",false)))
					var target := int(e.get("target",-1))
					if target >= 0 and target < board.size():
						var id := str(board[target].get("id",""))
						duel_wins[id] = int(duel_wins.get(id,0))+1
				first_kill = false
			elif kind == "clutch" and actor == own_index:
				clutches += 1
	var assists := float(row.get("assists",0))/rounds
	var kast := float(row.get("kas",0))/rounds if row.has("kas") else 0.65
	var own_elo := int(c.get("elo",650))
	for player in lobby.get("ours",[]):
		if str(player.get("id","")) == "you":
			own_elo = int(player.get("elo",own_elo))
			break
	var opposition := float(lobby.get("enemy_avg",own_elo))
	var difficulty := clampf((opposition-float(own_elo))/900.0,-0.35,0.45)
	var modern:=RatingV2.version_of(row)==RatingV2.CURRENT
	var extra_context:=clampf((kast-0.65)*0.50,-0.18,0.18)+minf(0.16,assists*0.4)+minf(0.18,float(trades)*0.035)+minf(0.24,float(clutches)*0.12)+minf(0.12,float(opens)*0.025)
	# V2 already includes those actions, so avoid amplifying the same events twice.
	var impact := (rating-1.0)+(extra_context*0.5 if modern else extra_context)
	var strong_rating:=1.25 if modern else 1.15
	if rating >= strong_rating:
		impact += difficulty*0.40
	if bool(result.get("won",false)):
		impact += 0.07
	if not board.is_empty() and int(result.get("mvp_index",-1)) == own_index and rating >= strong_rating:
		impact += 0.10
	var reason := "MADE A GOOD IMPRESSION"
	if clutches > 0:
		reason = "REMEMBERS YOUR CLUTCH"
	elif assists >= 0.20 or trades >= 3:
		reason = "LIKED YOUR TEAMPLAY"
	elif rating >= (1.46 if modern else 1.35):
		reason = "IMPRESSED BY YOUR PERFORMANCE"
	elif opens >= 3:
		reason = "LIKED YOUR OPENING DUELS"
	return {"impact":clampf(impact,-0.8,1.25),"reason":reason,"rating":rating,"duel_wins":duel_wins}

static func _remember(c: Dictionary,s: Dictionary,id: String,impression: Dictionary,reaction: Dictionary,rival: bool = false) -> void:
	var impact := float(impression["impact"])
	var reason := str(impression["reason"])
	var conflict: bool = bool(reaction.get("role_conflict",false)) and float(reaction.get("stress",0.0)) > 2.0
	if conflict:
		impact -= 0.50 + float(Dialogue.traits(id)["ambition"])*0.002
		reason = "BAD MATCH IMPRESSION"
	var previous_party := Social._party_memory(c,s,id)
	if rival:
		var duels := int(impression["duel_wins"].get(id,0))
		if impact < 0.40 and duels < 3:
			# Keep opponent disappointment for party decisions only. Friend
			# requests and the wider social graph retain their old positive-only rule.
			var rough := minf(0.0,impact)
			var party_row: Dictionary=s["impressions"].get(id,{})
			party_row["party_day"]=int(c.get("day",1))
			party_row["party_impact"]=clampf(rough*0.55+previous_party*0.40,-0.45,0.45)
			party_row["party_reason"]="BAD OPPONENT IMPRESSION" if rough<=-0.12 else "NEUTRAL OPPONENT IMPRESSION"
			s["impressions"][id]=party_row
			return
		impact = impact*0.72 + minf(0.22,float(duels)*0.045)
		reason = "RESPECTS YOU AS AN OPPONENT"
	var previous := Social._memory(c,s,id)
	var combined := clampf(impact*0.75+previous*0.40,-0.8,1.25)
	var combined_party := clampf(impact*0.75+previous_party*0.40,-0.8,1.25)
	s["impressions"][id] = {"day":int(c.get("day",1)),"impact":combined,"reason":reason,"last_rating":impression["rating"],"party_day":int(c.get("day",1)),"party_impact":combined_party,"party_reason":reason}
	if not rival and not conflict and impact >= 0.45:
		Dialogue.adjust(s,id,roundi(minf(6.0,impact*5.0)),2,0)

static func friend_request_reason(c: Dictionary, id: String) -> String:
	var s := Social.social(c)
	var reason := Social._friend_reason(c,s,id)
	if not reason.is_empty():
		return reason
	var r: Dictionary = s["friend_requests"].get(id,{})
	if str(r.get("status","")) in ["PENDING","INCOMING"]:
		return "REQUEST ALREADY OPEN"
	if int(c.get("day",1)) < int(s["friend_cooldown"].get(id,0)):
		return "REQUEST COOLDOWN"
	var pending := 0
	for entry in s["friend_requests"].values():
		pending += int(entry.get("status","") == "PENDING")
	if pending >= REQUEST_PENDING_LIMIT:
		return "PENDING REQUEST LIMIT"
	if int(s["request_count"]) >= REQUEST_LIMIT:
		return "DAILY REQUEST LIMIT"
	return ""

static func friend_accept_reason(c: Dictionary, id: String) -> String:
	return Social._friend_reason(c,Social.social(c),id)

static func request_rows(s: Dictionary,direction: String) -> Array:
	var rows: Array = []
	for id in s["friend_requests"]:
		var entry: Dictionary = s["friend_requests"][id]
		if str(entry.get("direction","OUT"))!=direction:
			continue
		var row := entry.duplicate()
		row["id"]=str(id)
		rows.append(row)
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var open_a: bool = a.get("status","") in ["PENDING","INCOMING"]
		var open_b: bool = b.get("status","") in ["PENDING","INCOMING"]
		if open_a!=open_b:
			return open_a
		return int(a.get("sent_minute",int(a.get("sent",0))*1440))>int(b.get("sent_minute",int(b.get("sent",0))*1440)))
	return rows

static func friend_status(c: Dictionary, id: String) -> String:
	var s := Social.social(c)
	if id in s["friends"] or (Social._current_team_mate(c,id) and not _blocked(s,id)):
		return "FRIEND"
	return str(s["friend_requests"].get(id,{}).get("status",""))

static func request_friend(c: Dictionary, id: String) -> String:
	var reason := friend_request_reason(c,id)
	if not reason.is_empty():
		return reason
	var s := Social.social(c)
	var day := int(c.get("day",1))
	var key := "%s/%s/%d" % [Accounts.active_id(c),id,day]
	var roll := float(posmod(key.hash(),10000))/10000.0
	var chance := Social._interest(c,s,id)
	var wait := 20 + posmod((key+"/wait").hash(),161)
	var due := Dialogue.minute(c)+wait
	s["friend_requests"][id] = {"status":"PENDING","direction":"OUT","sent":day,"sent_minute":Dialogue.minute(c),"expires":day+REQUEST_EXPIRY_DAYS,"due":floori(float(due)/1440.0)+1,"due_minute":due,"roll":roll,"chance":chance}
	s["request_count"] = int(s["request_count"])+1
	return "FRIEND REQUEST SENT"

static func respond_friend(c: Dictionary, id: String, accept: bool) -> bool:
	var s := Social.social(c)
	var r: Dictionary = s["friend_requests"].get(id,{})
	if r.get("status","") != "INCOMING":
		return false
	if accept and not Social._friend_reason(c,s,id).is_empty():
		return false
	r["status"] = "ACCEPTED" if accept else "DECLINED"
	r["resolved"] = int(c.get("day",1))
	if accept:
		s["friends"].append(id)
		s["friend_links"][id] = Dialogue.new_friend_link(c,s,id,"INCOMING")
		s["legacy_contacts"].erase(id)
		Dialogue.emit(c,s,id,"ADD","FRIEND")
	else:
		s["friend_cooldown"][id] = int(c.get("day",1))+REQUEST_COOLDOWN
	return true

static func cancel_friend(c: Dictionary, id: String) -> bool:
	var s := Social.social(c)
	var r: Dictionary = s["friend_requests"].get(id,{})
	if r.get("status","") != "PENDING":
		return false
	r["status"] = "CANCELLED"
	r["resolved"] = int(c.get("day",1))
	s["friend_cooldown"][id] = int(c.get("day",1))+7
	return true

static func set_friend(career: Dictionary, id: String, enabled: bool) -> void:
	if enabled:
		request_friend(career,id)
		return
	var s := Social.social(career)
	if Social._current_team_mate(career,id) and not _blocked(s,id):
		return
	if id in s["team_friends"]:
		s["team_friends"].erase(id)
		Social._remove_reciprocal_team_friend(career,id)
	if id in s["friends"]:
		s["friends"].erase(id)
		s["friend_links"].erase(id)
		s["party_reciprocity"].erase(id)
		s["reciprocal_offers"].erase(id)
		s["invites"].erase(id)
		s["invite_expiry"].erase(id)
		s["friend_requests"].erase(id)
		s["friend_cooldown"][id] = int(career.get("day",1))+7
