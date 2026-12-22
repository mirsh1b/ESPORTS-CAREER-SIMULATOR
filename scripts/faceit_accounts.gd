extends "res://scripts/faceit_accounts/common.gd"

const Accounts = preload("res://scripts/faceit_accounts/accounts.gd")

# Private metadata belongs to the frozen lobby, never to the public scoreboard.
# Explicit invitations and rematches keep the requested account; only ordinary
# autonomous queue decisions carry the psychological intent.
static func freeze_alt_motives(c: Dictionary,lobby: Dictionary,day: int,teams: Array,rematch: bool = false) -> void:
	var frozen := {}
	for team in teams:
		for profile in team:
			var id := str(profile.get("id",""))
			if not id.begins_with("npc_alt_"): continue
			var record := Accounts.alias_record(c,id)
			var person := Accounts.owner(c,id)
			if record.is_empty() or person.is_empty(): continue
			var intent: Dictionary=person.get("_npc_account_intents",{}).get(str(day),{})
			var motive := {}
			if bool(record.get("darknet_contract",false)):
				motive={"reason":"BOOST_CONTRACT","day":day}
			elif rematch:
				motive={"reason":"REMATCH","day":day}
			elif id in lobby.get("party_ids",[]):
				motive={"reason":"PARTY_INVITATION","day":day}
			elif str(intent.get("account",""))==id:
				motive=intent.duplicate(true)
			else:
				motive={"reason":"UNRECORDED","day":day}
			motive["owner"]=str(person["id"])
			frozen[id]=motive
	lobby["_npc_alt_motives"]=frozen

# Write only after real settlement. Old saves/rooms never acquire fabricated
# motives; the account's match history and ELO remain the authoritative ledger.
static func record_alt_usage(person: Dictionary,record: Dictionary,entry: Dictionary,lobby: Dictionary = {},background: bool = false,c: Dictionary={}) -> void:
	var id := str(record.get("id",""))
	if id==str(person.get("id","")) or not id.begins_with("npc_alt_"): return
	var day := int(entry.get("day",1))
	if day<1 or bool(entry.get("generated_history",false)): return
	var match_id := str(entry.get("profile_match_id",""))
	if match_id.is_empty() or match_id=="0": return
	var usage: Dictionary=record.get("alt_usage",{}) if record.get("alt_usage",{}) is Dictionary else {}
	var events: Array=usage.get("events",[]) if usage.get("events",[]) is Array else []
	if events.any(func(e): return str(e.get("match_id",""))==match_id): return
	var motive: Dictionary=lobby.get("_npc_alt_motives",{}).get(id,{})
	if motive.is_empty() and background:
		var intent: Dictionary=person.get("_npc_account_intents",{}).get(str(day),{})
		if str(intent.get("account",""))==id: motive=intent
	var reason := "BOOST_CONTRACT" if bool(record.get("darknet_contract",false)) else str(motive.get("reason","UNRECORDED"))
	if not motive.is_empty() and str(motive.get("owner",person["id"]))!=str(person["id"]): reason="UNRECORDED"
	events.append({"match_id":match_id,"day":day,"owner":str(person["id"]),"reason":reason,"inputs":motive.get("inputs",{}).duplicate(true),"role":str(motive.get("role",""))})
	while events.size()>64: events.pop_front()
	var totals: Dictionary=usage.get("totals",{}) if usage.get("totals",{}) is Dictionary else {}
	totals[reason]=int(totals.get(reason,0))+1
	usage["events"]=events
	usage["totals"]=totals
	record["alt_usage"]=usage
	if reason=="FRIENDS" and not c.is_empty() and not bool(record.get("darknet_contract",false)):
		LinkConsent.consider_alt_disclosure(c,person,motive,day,lobby)

# Only a successful private ASK discloses a past reason. Identity evidence by
# itself does not reveal the NPC's private mood or the account's future intent.
static func disclosed_alt_motive(record: Dictionary) -> Dictionary:
	var events: Array=record.get("alt_usage",{}).get("events",[])
	for i in range(events.size()-1,-1,-1):
		var e: Dictionary=events[i]
		if str(e.get("owner",""))!=str(record.get("owner","")): continue
		if str(e.get("reason","")) in ["UNRECORDED",""]: return {}
		return {"reason":str(e["reason"]),"day":int(e["day"]),"kind":"USE"}
	var origin: Dictionary=record.get("alt_origin",{})
	if str(origin.get("owner",""))!=str(record.get("owner","")): return {}
	var reason := str(origin.get("reason",""))
	if reason in ["","HISTORICAL_IMPORT","UNRECORDED"]: return {}
	return {"reason":reason,"day":int(origin.get("day",1)),"kind":"CREATE"}

static func alt_motive_label(reason: String,ru: bool) -> String:
	var labels := {"TILT":["Серия поражений и тильт","Losing streak and tilt"],"PROTECT_ELO":["Желание сохранить рейтинг основы","Protecting main-account rating"],"FRIENDS":["Желание поиграть с друзьями другого рейтинга","Playing with friends of a different rank"],"EXPERIMENT":["Освоение другой роли","Experimenting with another role"],"RELAX":["Игра без давления результата","Playing without ranking pressure"],"ANONYMITY":["Желание остаться анонимным","Seeking anonymity"],"RETURN_AFTER_BAN":["Возвращение после окончания бана","Returning after a completed suspension"],"ONLY_ACCOUNT":["Нет доступной основы","No available main account"],"PARTY_INVITATION":["Приглашение в группу","Party invitation"],"REMATCH":["Повторный матч на том же аккаунте","Rematch on the same account"],"BOOST_CONTRACT":["Рабочий заказ","Contract work"]}
	return str(labels.get(reason,["Причина неизвестна","Unknown reason"])[0 if ru else 1])

# Cheap necessary conditions, shared with callers that can avoid scanning history.
static func suspicion_eligible(p: Dictionary) -> bool:
	return p.get("id", "you") != "you" and int(p.get("elo", 0)) <= 1800 and int(p.get("matches", 0)) <= 100

static func suspected(p: Dictionary, recent: Dictionary) -> bool:
	# Observable signal, including talented legitimate newcomers; not an identity claim.
	return suspicion_eligible(p) and int(recent.get("count", 0)) >= 5 and float(recent.get("kd", 0.0)) >= 1.35 and float(recent.get("rating", -1.0)) >= 1.20

static func investigation(c: Dictionary, id: String) -> Dictionary:
	var social: Dictionary = c.get("faceit_social", {})
	var investigations: Dictionary = social.get("account_investigations", {}) if social.get("account_investigations", {}) is Dictionary else {}
	social["account_investigations"] = investigations
	c["faceit_social"] = social
	if not investigations.get(id) is Dictionary:
		investigations[id] = {}
	var info: Dictionary = investigations[id]
	var defaults := {"last_day": -100, "attempts": 0, "revealed": "", "reply": "", "confidence": 0, "clues": {}, "candidates": [], "log": [], "last_method": "", "findings": {}}
	for key in defaults:
		if not info.has(key) or not Schema.compatible(info[key], defaults[key]):
			info[key] = defaults[key]
	if not str(info["revealed"]).is_empty():
		info["confidence"] = 100
	return info

static func encountered(c: Dictionary, id: String) -> bool:
	var social: Dictionary = c.get("faceit_social", {})
	return int(social.get("shared_matches", {}).get(id, {}).get("played", 0)) > 0 or int(social.get("rivals", {}).get(id, {}).get("played", 0)) > 0

static func can_investigate(c: Dictionary, id: String, method: String) -> bool:
	var social: Dictionary = c.get("faceit_social", {})
	var player_blocked: Variant = social.get("blocked",[])
	if id == "you" or not encountered(c, id) or not method in INVESTIGATION_METHODS:
		return false
	if player_blocked is Array and (id in player_blocked or owner_id(id) in player_blocked):
		return false
	var target: Dictionary = Accounts.alias_record(c,id) if id.begins_with("npc_alt_") else Accounts.owner(c,id)
	var target_payload: Variant = target.get("faceit_account_payload",{})
	var target_social: Variant = target_payload.get("faceit_social",target.get("faceit_social",{})) if target_payload is Dictionary else target.get("faceit_social",{})
	if target_social is Dictionary:
		var target_blocked: Variant = target_social.get("blocked",[])
		var target_muted: Variant = target_social.get("muted",[])
		if target_blocked is Array and ("you" in target_blocked or owner_id("you") in target_blocked):
			return false
		if target_muted is Array and ("you" in target_muted or owner_id("you") in target_muted):
			return false
	var known_friends: Array = social.get("friends",[]).duplicate() if social.get("friends",[]) is Array else []
	var player_muted: Variant = social.get("muted",[])
	var muted_by_player: bool = player_muted is Array and (id in player_muted or owner_id(id) in player_muted)
	var team_friends: Variant = social.get("team_friends",[])
	if team_friends is Array:
		for friend_id in team_friends:
			if not known_friends.has(friend_id):
				known_friends.append(friend_id)
	if method in ["ASK", "CONTACTS"] and (not id in known_friends or muted_by_player):
		return false
	var info := investigation(c, id)
	# A trusted contact can be asked about a past decision even after their
	# identity was established indirectly. The same daily limit applies.
	return int(c.get("day", 1)) > int(info["last_day"]) and (str(info["revealed"]).is_empty() or method=="ASK")

# A shortlist deliberately contains plausible unrelated players. It is not proof.
static func _shortlist(c: Dictionary, id: String, rng: RandomNumberGenerator) -> Array:
	var record := Accounts.alias_record(c, id)
	var person := Accounts.owner(c, id)
	if person.is_empty():
		return []
	var candidates: Array = []
	for p in c.get("faceit_players", []):
		if p["id"] == person["id"] or p["id"] == id or int(p["elo"]) < 1500:
			continue
		if str(p.get("preferred_role", "")) == str(person.get("preferred_role", "")) and absf(float(p["skill"]) - float(person["skill"])) <= 14.0:
			candidates.append(str(p["id"]))
	var result: Array = []
	if not record.is_empty():
		result.append(str(record["owner"]))
	while result.size() < 3 and not candidates.is_empty():
		result.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
	result.sort()
	return result

static func _finding(c: Dictionary, id: String, method: String) -> String:
	var p := Accounts.npc_profile(c, id)
	if p.is_empty():
		p = Accounts.owner(c, id)
	var history: Array = p.get("history", [])
	var kills := 0
	var deaths := 0
	for row in history:
		kills += int(row.get("kills", 0))
		deaths += int(row.get("deaths", 0))
	match method:
		"HISTORY":
			return "%d ELO · %d matches · %.2f K/D" % [int(p.get("elo", 650)), int(p.get("matches", 0)), float(kills) / maxf(1.0, deaths)]
		"STYLE":
			return "%s · %.0f OVR" % [str(p.get("preferred_role", "")), float(p.get("skill", 0))]
		"CONTACTS":
			var count := 0
			var social: Dictionary = c.get("faceit_social",{})
			var friends: Array = social.get("friends",[]).duplicate() if social.get("friends",[]) is Array else []
			var team_friends: Variant = social.get("team_friends",[])
			if team_friends is Array:
				for friend_id in team_friends:
					if not friends.has(friend_id):
						friends.append(friend_id)
			for contact in p.get("career_life", {}).get("relations", {}):
				if contact in friends:
					count += 1
			return str(count)
	return ""

static func investigate_method(c: Dictionary, id: String, method: String) -> bool:
	if not can_investigate(c, id, method):
		return false
	var social: Dictionary = c["faceit_social"]
	var info := investigation(c, id)
	var day := int(c.get("day", 1))
	info["last_day"] = day
	info["last_method"] = method
	info["attempts"] = int(info["attempts"]) + 1
	var record := Accounts.alias_record(c, id)
	var trust := int(social.get("bonds", {}).get(id, {}).get("trust", 40))
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s:%s:%d:%d:%s" % [active_id(c), id, day, int(info["attempts"]), method]).hash()
	var confidence := int(info["confidence"])
	var reply := "NO_MATCH"
	if method == "ASK":
		var already_known := not str(info["revealed"]).is_empty()
		var chance := clampf(0.08 + float(trust) * 0.006 + float(confidence) * 0.002, 0.08, 0.76)
		if not record.is_empty() and rng.randf() < chance:
			info["revealed"] = record["owner"]
			var disclosure := disclosed_alt_motive(record)
			if not disclosure.is_empty(): info["disclosed_alt_motive"]=disclosure
			reply = ("MOTIVE_UNKNOWN" if disclosure.is_empty() else "MOTIVE_DISCLOSED") if already_known else "MAIN_DISCLOSED"
		else:
			reply = "MOTIVE_REFUSED" if already_known else (["REFUSED", "EVASIVE", "NOT_MY_ALT"][rng.randi_range(0, 2)] if not record.is_empty() else "NOT_MY_ALT")
	else:
		var chance := {"HISTORY": 0.72, "STYLE": 0.58, "CONTACTS": 0.48}
		var found := rng.randf() < float(chance[method]) if not record.is_empty() else rng.randf() < 0.12
		if found:
			var clues: Dictionary = info["clues"]
			var previous := int(clues.get(method, 0))
			var gain := 24 if previous == 0 else (12 if previous == 1 else 4)
			clues[method] = previous + 1
			info["findings"][method] = _finding(c, id, method)
			confidence = mini(95 if not record.is_empty() else 35, confidence + gain)
			reply = "CLUE_FOUND"
			if method in ["STYLE", "CONTACTS"] and info["candidates"].is_empty():
				info["candidates"] = _shortlist(c, id, rng)
			if not record.is_empty() and clues.size() >= 2 and confidence >= 65 and rng.randf() < 0.40:
				info["revealed"] = record["owner"]
				reply = "MAIN_FOUND"
	if not str(info["revealed"]).is_empty():
		confidence = 100
		info["candidates"] = [info["revealed"]]
	info["confidence"] = confidence
	info["reply"] = reply
	var log: Array = info["log"]
	log.push_front({"day": day, "method": method, "reply": reply, "confidence": confidence})
	while log.size() > 12:
		log.pop_back()
	return true

static func investigate(c: Dictionary, id: String, direct: bool) -> bool:
	return investigate_method(c, id, "ASK" if direct else "HISTORY")

static func create(c: Dictionary, raw: String, position := 0) -> bool:
	return Accounts.create(c, raw, position)

static func signed_in(c: Dictionary) -> bool:
	return Accounts.signed_in(c)

static func sign_out(c: Dictionary) -> void:
	Accounts.sign_out(c)

static func delete_owned(c: Dictionary, id: String, pin: String = "") -> bool:
	return Accounts.delete_owned(c, id, pin)

static func transition(c: Dictionary, action: String, value: String, pin: String, persist: Callable, position := 0) -> String:
	return Accounts.transition(c, action, value, pin, persist, position)

static func matches_session(c: Dictionary, lobby: Dictionary) -> bool:
	return Accounts.matches_session(c, lobby)

static func set_local_pin(c: Dictionary, old_pin: String, new_pin: String) -> bool:
	return Accounts.set_local_pin(c, old_pin, new_pin)

static func avatar_choice(c: Dictionary, id: String = "") -> int:
	return Accounts.avatar_choice(c, id)

static func set_avatar(c: Dictionary, choice: int) -> bool:
	return Accounts.set_avatar(c, choice)

static func owner(c: Dictionary, id: String) -> Dictionary:
	return Accounts.owner(c, id)

static func alias_record(c: Dictionary, id: String) -> Dictionary:
	return Accounts.alias_record(c, id)

static func aliases_for(c: Dictionary, id: String) -> Array:
	return Accounts.aliases_for(c, id)

static func _create_npc(c: Dictionary, p: Dictionary, rng: RandomNumberGenerator, established: bool, motive: Dictionary = {}) -> bool:
	return Accounts._create_npc(c, p, rng, established, motive)

static func ensure_npcs(c: Dictionary) -> void:
	Accounts.ensure_npcs(c)

static func daily(c: Dictionary, day: int) -> void:
	Accounts.daily(c, day)

static func npc_profile(c: Dictionary, id: String) -> Dictionary:
	return Accounts.npc_profile(c, id)

static func primary_profile(p: Dictionary) -> Dictionary:
	return Accounts.primary_profile(p)

static func npc_profiles(c: Dictionary) -> Array:
	return Accounts.npc_profiles(c)

static func aliases_by_owner(c: Dictionary) -> Dictionary:
	return Accounts.aliases_by_owner(c)

static func background_profile(c: Dictionary, p: Dictionary, day: int, by_owner: Dictionary, minute: int=-1) -> Dictionary:
	return Accounts.background_profile(c, p, day, by_owner, minute)

static func daily_alt_intent(c: Dictionary,p: Dictionary,day: int,alternatives: Array) -> Dictionary:
	return Accounts.daily_alt_intent(c, p, day, alternatives)
