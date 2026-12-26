extends "res://scripts/faceit_rules/common.gd"

# Resolve the actual professional roster first. The contract/market roster is
# authoritative when present; career-life club tags are a migration fallback.
# This function never calls social(), so it is safe inside social-state repair.
static func current_team_friend_ids(c: Dictionary, id: String) -> Array:
	if id.is_empty() or id.begins_with("npc_alt_"):
		return []
	var tag := ""
	var own_blocked: Array = []
	var own_person: Dictionary = {}
	if id == "you":
		if not Accounts.has_account(c): return []
		var account: Dictionary=Accounts.state(c)["own"].get(Accounts.active_id(c),{})
		if str(account.get("account_uid","faceit_you_"+Accounts.active_id(c)))!="faceit_you_main": return []
		tag = str(c.get("pro_career",{}).get("contract",{}).get("tag",""))
		var initial_player_social: Variant = c.get("faceit_social",{})
		if initial_player_social is Dictionary and initial_player_social.get("blocked",[]) is Array:
			own_blocked = initial_player_social.get("blocked",[])
	else:
		own_person = Accounts.owner(c,id)
		if own_person.is_empty() or own_person.has("retired_day") or bool(own_person.get("faceit_no_account",false)):
			return []
		if not RankedContacts.original(own_person): return []
		tag = str(own_person.get("career_life",{}).get("club",""))
		var own_payload: Variant = own_person.get("faceit_account_payload",{})
		var own_social: Variant = own_payload.get("faceit_social",own_person.get("faceit_social",{})) if own_payload is Dictionary else own_person.get("faceit_social",{})
		if own_social is Dictionary and own_social.get("blocked",[]) is Array:
			own_blocked = own_social.get("blocked",[])
	var market: Variant = c.get("club_market",{})
	var clubs: Variant = market.get("clubs",{}) if market is Dictionary else {}
	var roster: Variant = []
	var roster_authoritative := false
	var self_in_roster := id == "you"
	if id == "you":
		if tag.is_empty():
			return []
		var player_club: Variant = clubs.get(tag,{}) if clubs is Dictionary else {}
		var player_roster: Variant = player_club.get("roster",[]) if player_club is Dictionary else []
		if player_club is Dictionary and player_club.has("roster") and player_roster is Array:
			roster = player_roster
			roster_authoritative = true
	else:
		# Search the market's real rosters first. Career-life club tags can lag
		# behind a transfer, while the contract ledger already knows the move.
		if clubs is Dictionary:
			for candidate_tag in clubs:
				var candidate_club: Variant = clubs[candidate_tag]
				var candidate_roster: Variant = candidate_club.get("roster",[]) if candidate_club is Dictionary else []
				if not candidate_roster is Array:
					continue
				for row in candidate_roster:
					if row is Dictionary and str(row.get("id","")) == id:
						tag = str(candidate_tag)
						roster = candidate_roster
						roster_authoritative = true
						self_in_roster = true
						break
				if roster_authoritative:
					break
		if not roster_authoritative and not tag.is_empty():
			var life_club: Variant = clubs.get(tag,{}) if clubs is Dictionary else {}
			var life_roster: Variant = life_club.get("roster",[]) if life_club is Dictionary else []
			if life_club is Dictionary and life_club.has("roster") and life_roster is Array:
				roster = life_roster
				roster_authoritative = true
				self_in_roster = false
			elif clubs is Dictionary and not clubs.is_empty():
				# A populated market with no matching roster entry means this
				# player has left the professional roster; ignore stale life tags.
				return []
	if tag.is_empty():
		return []
	var roster_ids: Array = []
	if roster_authoritative:
		for row in roster:
			if not row is Dictionary:
				continue
			var member_id := str(row.get("id",""))
			if member_id.is_empty():
				continue
			if member_id == id:
				self_in_roster = true
			elif not roster_ids.has(member_id):
				roster_ids.append(member_id)
	else:
		for candidate in c.get("faceit_players",[]):
			if not candidate is Dictionary:
				continue
			var member_id := str(candidate.get("id",""))
			if member_id.is_empty() or str(candidate.get("career_life",{}).get("club","")) != tag:
				continue
			if member_id == id:
				self_in_roster = true
			elif not roster_ids.has(member_id):
				roster_ids.append(member_id)
	if id != "you" and not self_in_roster:
		return []
	var human_tag := str(c.get("pro_career",{}).get("contract",{}).get("tag",""))
	if id != "you" and human_tag == tag and not roster_ids.has("you"):
		roster_ids.append("you")
	var player_social: Variant = c.get("faceit_social",{})
	var player_blocked: Array = player_social.get("blocked",[]) if player_social is Dictionary and player_social.get("blocked",[]) is Array else []
	var out: Array = []
	for member_id in roster_ids:
		if member_id == id or member_id.is_empty():
			continue
		if member_id in own_blocked or Accounts.owner_id(member_id) in own_blocked:
			continue
		if member_id == "you":
			if not Accounts.has_account(c): continue
			var account: Dictionary=Accounts.state(c)["own"].get(Accounts.active_id(c),{})
			if str(account.get("account_uid","faceit_you_"+Accounts.active_id(c)))!="faceit_you_main": continue
			if id in player_blocked or Accounts.owner_id(id) in player_blocked:
				continue
			out.append("you")
			continue
		var member := Accounts.owner(c,member_id)
		if member.is_empty() or member.has("retired_day") or bool(member.get("faceit_no_account",false)):
			continue
		if not RankedContacts.original(member): continue
		var member_payload: Variant = member.get("faceit_account_payload",{})
		var member_social: Variant = member_payload.get("faceit_social",member.get("faceit_social",{})) if member_payload is Dictionary else member.get("faceit_social",{})
		var member_blocked: Array = member_social.get("blocked",[]) if member_social is Dictionary and member_social.get("blocked",[]) is Array else []
		if id in member_blocked or Accounts.owner_id(id) in member_blocked:
			continue
		out.append(member_id)
	out.sort()
	return out

static func _current_team_mate(c: Dictionary, id: String) -> bool:
	return id != "you" and current_team_friend_ids(c,"you").has(id)

# A former teammate can be unfriended or blocked. Remove the reciprocal
# account-scoped team snapshot too, so the NPC does not keep showing "you".
static func _remove_reciprocal_team_friend(c: Dictionary, id: String) -> void:
	if id.is_empty() or id == "you" or id.begins_with("npc_alt_"):
		return
	var person := Accounts.owner(c,id)
	if person.is_empty():
		return
	var payload: Variant = person.get("faceit_account_payload",{})
	var raw_social: Variant = payload.get("faceit_social",person.get("faceit_social",{})) if payload is Dictionary else person.get("faceit_social",{})
	var social: Dictionary = raw_social.duplicate(true) if raw_social is Dictionary else {}
	var team_friends: Variant = social.get("team_friends",[])
	if team_friends is Array:
		team_friends.erase("you")
	var friends: Variant = social.get("friends",[])
	if friends is Array:
		friends.erase("you")
	var links: Variant = social.get("friend_links",{})
	if links is Dictionary:
		links.erase("you")
	if payload is Dictionary and not payload.is_empty():
		payload["faceit_social"] = social
		person["faceit_account_payload"] = payload
	else:
		person["faceit_social"] = social

static func _friend_reason(c: Dictionary, s: Dictionary, id: String) -> String:
	if c.get("npc_generations", {}).get("retired", {}).has(Accounts.owner_id(id)):
		return "RETIRED"
	var p := contact_profile(c, id)
	if id == "you" or p.is_empty():
		return "PLAYER NOT FOUND"
	if bool(Accounts.owner(c,id).get("faceit_no_account",false)): return "NO FACEIT ACCOUNT"
	if _blocked(s, id) or id in s["muted"]:
		return "COMMUNICATION RESTRICTED"
	if id in s["friends"] or id in s.get("team_friends",[]) or _current_team_mate(c,id):
		return "ALREADY FRIENDS"
	if s["friends"].size() >= FRIEND_LIMIT:
		return "FRIEND LIST FULL"
	return ""

# The NPC judges public results and personal encounters, not hidden player OVR.
# Memories decay, whereas established friendship is not tied to current Elo.
static func _memory(c: Dictionary, s: Dictionary, id: String) -> float:
	var m: Dictionary = s["impressions"].get(id,{})
	var age := maxi(0,int(c.get("day",1))-int(m.get("day",1)))
	return float(m.get("impact",0.0)) * pow(0.94,float(age))

# Party decisions remember both teammates and opponents, including a weak
# negative impression when an opponent previously had a rough match.
static func _party_memory(c: Dictionary,s: Dictionary,id: String) -> float:
	var m: Dictionary=s["impressions"].get(id,{})
	var day := int(m.get("party_day",m.get("day",1)))
	var age := maxi(0,int(c.get("day",1))-day)
	# Keep a match impression recognizable for several weeks without letting it dominate.
	return float(m.get("party_impact",m.get("impact",0.0)))*pow(0.975,float(age))

static func _interest(c: Dictionary,s: Dictionary,id: String,encounter_weight: float = 0.42,quality_weight: float = 0.15,familiarity_weight: float = 1.0,party_memory: bool = false) -> float:
	var p := contact_profile(c,id)
	if p.is_empty():
		return 0.0
	var record: Dictionary = s["shared_matches"].get(id,{})
	var played := int(record.get("played",0))
	var rivals := int(s["rivals"].get(id,{}).get("played",0))
	var dm_days := int(s.get("dm_encounters",{}).get(id,{}).get("days",0))
	var known: bool = played+rivals > 0 or dm_days>=2
	var traits := Dialogue.traits(id)
	var bond := Dialogue.bond(s,id)
	var gap := _gap(c,p)
	var upward := maxi(0,int(p.get("elo",650))-int(c.get("elo",650)))
	var personality_factor := 0.07 if personality(id) == "FRIENDLY" else (-0.08 if personality(id) == "TOXIC" else 0.0)
	var sociability := (float(traits["sociability"])-50.0)*0.0025
	var avg := float(record.get("our_rating_sum",0.0))/maxf(1.0,float(record.get("our_rated",0))) if int(record.get("our_rated",0)) > 0 else 1.0
	var recent := _party_memory(c,s,id) if party_memory else _memory(c,s,id)
	var trust := (float(bond["trust"])-40.0)*0.004
	var chemistry := float(bond["chemistry"])*0.002
	var tension := float(bond["tension"])*0.007
	var affinity := float(s["relationships"].get(id,0))*0.012
	var familiarity := minf(0.20,log(1.0+float(played))*0.095 + minf(0.06,float(rivals)*0.02)+minf(0.06,float(dm_days)*0.012))*familiarity_weight
	var quality := clampf((avg-1.0)*quality_weight,-0.12,0.12)
	var authority := Respect.score(c,{},-1,true)
	var chance := 0.11 + personality_factor + sociability + familiarity + trust + chemistry + affinity + quality + recent*encounter_weight - tension + Respect.party_bonus(authority)
	if Special.is_identity(Accounts.owner_id(id)): chance*=Special.party_factor(float(bond["trust"]),float(bond["tension"]))
	# Cold requests are possible, but an elite stranger has no reason to add
	# a rookie. A remarkable actual encounter can change that, even across ranks.
	if not known:
		return clampf((chance*0.42)*exp(-float(maxi(0,gap-100))/(420.0+authority*7.0)),0.0,0.12+authority*0.0015) if gap < 1200 or authority>=65.0 else 0.0
	var memory_scale := clampf(encounter_weight/0.42,0.0,1.0)
	var distance := exp(-float(maxi(0,gap-180))/(750.0+maxf(0.0,recent)*850.0*memory_scale))
	var ambition := float(traits["ambition"])/100.0
	var selectivity := 1.0-clampf(float(upward)/3500.0,0.0,0.8)*ambition*0.35
	return clampf(chance*distance*selectivity,0.0,0.94)

static func _request_outcome(c: Dictionary, s: Dictionary, id: String, request: Dictionary) -> bool:
	if not _friend_reason(c,s,id).is_empty():
		return false
	var chance := float(request.get("chance",_interest(c,s,id)))
	return float(request.get("roll",1.0)) < chance

static func _resolve_requests(c: Dictionary, s: Dictionary, day: int) -> void:
	var requests: Dictionary = s["friend_requests"]
	for key in requests.keys():
		var id := str(key)
		var r = requests[id]
		if not r is Dictionary:
			requests.erase(id)
			continue
		if _blocked(s,id):
			requests.erase(id)
			continue
		if not r.has("direction"):
			r["direction"] = "IN" if r.get("status","")=="INCOMING" or (not r.has("due_minute") and r.has("reason")) else "OUT"
		if r.get("status","")=="PENDING" and day>=int(r.get("expires",int(r.get("sent",day))+REQUEST_EXPIRY_DAYS)):
			r["status"] = "EXPIRED"
			r["resolved"] = day
			s["friend_cooldown"][id] = day+REQUEST_COOLDOWN
			continue
		if str(r.get("status","")) == "PENDING" and (Dialogue.minute(c) >= int(r["due_minute"]) if r.has("due_minute") else day >= int(r.get("due", day+1))):
			# Friend requests are asynchronous: wait until the NPC can check messages.
			var person := Accounts.owner(c,id)
			if person.is_empty():
				continue
			var now := Dialogue.minute(c)
			var status := Activity.routine_status(c,person,day,int(c.get("calendar",{}).get("minute",int(s["queue_hour"])*60)))
			if status!="ONLINE" or live_owners(c).has(Accounts.owner_id(id)):
				continue
			if not Dialogue.Policy.has_attention(id,now,Dialogue.bond(s,id),inbox_context(c,s,id)):
				continue
			r["read_minute"] = now
			var accepted := _request_outcome(c,s,id,r)
			r["status"] = "ACCEPTED" if accepted else "DECLINED"
			r["resolved"] = day
			if accepted:
				s["friends"].append(id)
				s["friend_links"][id] = Dialogue.new_friend_link(c,s,id,"REQUEST")
				s["legacy_contacts"].erase(id)
				Dialogue.emit(c,s,id,"ADD","FRIEND")
			else:
				s["friend_cooldown"][id] = day + REQUEST_COOLDOWN
		elif str(r.get("status","")) == "INCOMING" and day >= int(r.get("due",day+1)):
			r["status"] = "EXPIRED"
			r["resolved"] = day
			s["friend_cooldown"][id] = day + 7
		elif str(r.get("status","")) not in ["PENDING","INCOMING"] and day - int(r.get("resolved",day)) > 30:
			requests.erase(id)

static func _migrate_friends(c: Dictionary, s: Dictionary) -> void:
	if bool(s.get("friendship_v2",false)):
		return
	# Old instant-add links lack consent. Keep childhood friends on main,
	# and genuinely established contacts; archive all other links without
	# erasing match history, chat, trust, blocks or account progress.
	var kept: Array = []
	var removed: Array = []
	for raw in s["friends"]:
		var id := str(raw)
		if id in kept or id == "you" or _blocked(s,id):
			continue
		var shared := int(s["shared_matches"].get(id,{}).get("played",0))
		var p := contact_profile(c,id)
		var starter: bool = id in STARTER_FRIENDS and Accounts.active_id(c) == "main" and RankedContacts.original(p)
		if starter or (not p.is_empty() and shared >= 3 and int(Dialogue.bond(s,id)["trust"]) >= 45 and _gap(c,p) <= 900):
			kept.append(id)
		else:
			removed.append(id)
	s["friends"] = kept
	for id in kept:
		s["friend_links"][id] = {"day":1 if id in STARTER_FRIENDS else int(c.get("day",1)),"source":"STARTER" if id in STARTER_FRIENDS else "ESTABLISHED","matches_at_start":0,"contact_days":0,"last_positive_day":-1}
	s["legacy_contacts"] = removed
	# Legacy incoming invitations could grant instant friendship. Drop them.
	s["invites"] = []
	s["invite_expiry"] = {}
	s["friendship_v2"] = true

static func inbox_context(c: Dictionary,s: Dictionary,id: String) -> Dictionary:
	var target := contact_profile(c,id)
	var traits := Dialogue.traits(id)
	var encounters := int(s["shared_matches"].get(id,{}).get("played",0))+int(s["rivals"].get(id,{}).get("played",0))
	var public_alias := Accounts.owner_id(id)!=id
	var kind := Activity.category(target) if not public_alias else ""
	var friendship := Dialogue.friendship(c,s,id)
	var context: Dictionary={"friend":id in s["friends"],"friend_level":int(friendship["level"]),"friend_active":bool(friendship["active"]),"target_respect":Respect.score(c,target,-1,true),"authority":Respect.score(c,{},-1,true),"sender_elo":int(c.get("elo",650)),"target_elo":int(target.get("elo",650)),"encounters":encounters,"professional":kind in ["T1","T2","T3"],"patience":traits["patience"],"sociability":traits["sociability"],"sender_account":Accounts.active_id(c)}
	# Only the selected public FACEIT account, never the owner's other slots.
	if not target.is_empty():
		context["dialogue_account_facts"]={"ELO":int(target.get("elo",650)),"MATCHES":int(target.get("matches",0))}
	var pair:=Communication.pair(c,{"id":"you","name":Accounts.nickname(c),"account_id":Accounts.active_id(c)},target)
	if not pair.is_empty(): context[Communication.STAMP]=pair
	return context

static func _review_friendships(c: Dictionary,s: Dictionary,day: int) -> void:
	if day <= int(s["friend_review_day"]):
		return
	s["friend_review_day"] = day
	for raw in s["friends"].duplicate():
		var id := str(raw)
		# Current professional teammates remain FACEIT friends while the
		# roster contract is active; a bad social roll cannot silently remove them.
		Dialogue.remember_friendship(c,s,id)
		if _current_team_mate(c,id):
			continue
		var bond := Dialogue.bond(s,id)
		if int(bond["trust"]) > 10 or int(bond["tension"]) < 80:
			continue
		# A serious falling out can end a friendship, but never merely an Elo change.
		var since := int(s["friend_links"].get(id,{}).get("day",day))
		if day-since < 7:
			continue
		s["friends"].erase(id)
		if s["team_friends"].has(id):
			s["team_friends"].erase(id)
			_remove_reciprocal_team_friend(c,id)
		s["friend_links"].erase(id)
		s["party_reciprocity"].erase(id)
		s["reciprocal_offers"].erase(id)
		s["invites"].erase(id)
		s["invite_expiry"].erase(id)
		s["friend_requests"][id] = {"status":"FRIENDSHIP ENDED","resolved":day,"due":day}
		s["friend_cooldown"][id] = day+REQUEST_COOLDOWN

# Always publish a fresh untyped array, as the legacy normalizer did. For a
# canonical roster the strict ordering proves uniqueness without a hash table
# or a sort. Old saves and noncanonical edits still take the original path.
static func _clean_friend_ids(rows: Array) -> Array:
	if not rows.is_typed():
		var previous: String = ""
		var canonical := true
		for raw in rows:
			if not raw is String or raw.is_empty() or raw=="you" or raw<=previous:
				canonical=false
				break
			previous=raw
		if canonical: return rows.duplicate()
	var unique: Dictionary={}
	var clean: Array=[]
	for raw in rows:
		var id:=str(raw)
		if id.is_empty() or id=="you" or unique.has(id): continue
		unique[id]=true
		clean.append(id)
	clean.sort()
	return clean

static func social(career: Dictionary) -> Dictionary:
	var has_account := Accounts.has_account(career)
	var s: Dictionary = career.get("faceit_social", {}) if has_account and career.get("faceit_social", {}) is Dictionary else {}
	var defaults := {"friends": STARTER_FRIENDS.duplicate() if Accounts.active_id(career) == "main" else [], "team_friends": [], "invites": [], "relationships": {}, "country": "EU", "last_invite_day": 0, "muted": [], "blocked": [], "shared_matches": {}, "queue_hour": 19, "community": "", "qualification": {}, "qualification_titles": 0, "invite_expiry": {}, "invite_cooldown": {}, "community_stats": {}, "commendations": {}, "season_titles": {}, "rivals": {}, "bonds": {}, "dialogue_feed": [], "dm_threads": {}, "dialogue_serial": 0, "last_social_tick": -10000, "last_unsolicited": -10000, "friend_requests": {}, "friend_cooldown": {}, "request_day": -1, "request_count": 0, "legacy_contacts": [], "friend_links": {}, "party_cooldown": {}, "friend_review_day": -1, "impressions": {}, "requeue_offers": {}, "requeue_until": {}, "social_offer_count": 0, "social_offer_day": -1, "dm_encounters": {}, "dm_offer_day": -10000, "dm_pending_offer": {}, "party_reciprocity": {}, "reciprocal_offers": {}, "reciprocal_tick": -10000, "reciprocal_day": -1, "reciprocal_prune_day": -1, "opponent_contact_until": {}, "opponent_party_offers": {}, "duel_offers": {}}
	for key in defaults:
		var fallback = defaults[key]
		var value = s.get(key)
		if not s.has(key) or (not (value is int or value is float) if fallback is int or fallback is float else typeof(value) != typeof(fallback)):
			s[key] = fallback
	s["country"] = "EU"
	# No active account: callers can read a neutral schema, not restore roster
	# friendships or resolve old requests into a nonexistent FACEIT account.
	if not has_account:
		s["friendship_v2"]=true
		return s
	var day := int(career.get("day", 1))
	if int(s["reciprocal_prune_day"])!=day:
		Reciprocity.prune(s,day)
		s["reciprocal_prune_day"]=day
	for id in s["invites"].duplicate():
		if career.get("npc_generations", {}).get("retired", {}).has(Accounts.owner_id(str(id))):
			s["invites"].erase(id)
			s["invite_expiry"].erase(id)
			s["requeue_offers"].erase(id)
			continue
		if not s["invite_expiry"].has(id):
			s["invite_expiry"][id] = day + 3
		if day >= int(s["invite_expiry"][id]) or _blocked(s,str(id)) or id in s["muted"]:
			s["invites"].erase(id)
			s["invite_expiry"].erase(id)
			s["requeue_offers"].erase(id)
	for id in s["opponent_party_offers"].keys():
		if not id in s["invites"]: s["opponent_party_offers"].erase(id)
	for id in s["duel_offers"].keys():
		var offer: Variant = s["duel_offers"][id]
		var outcome := ""
		if not _valid_duel_offer(offer):
			outcome="UNAVAILABLE"
		elif day>=int(offer["expires"]):
			outcome="EXPIRED"
		elif _blocked(s,str(id)) or id in s["muted"] or career.get("npc_generations",{}).get("retired",{}).has(Accounts.owner_id(str(id))):
			outcome="UNAVAILABLE"
		if not outcome.is_empty():
			s["duel_offers"].erase(id)
			_mark_duel_outcome(career,str(id),outcome)
	for id in s["opponent_contact_until"].keys():
		if day>=int(s["opponent_contact_until"][id]): s["opponent_contact_until"].erase(id)
	for id in s["reciprocal_offers"].keys():
		if not id in s["invites"]:
			s["reciprocal_offers"].erase(id)
	for id in s["requeue_until"].keys():
		if Dialogue.minute(career) >= int(s["requeue_until"][id]):
			s["requeue_until"].erase(id)
	career["faceit_social"] = s
	_migrate_friends(career,s)
	# Promote current roster members into the real account friend list so every
	# FACEIT system (party, messages, requeue, matchmaking and profile UI) sees
	# the same relationship. The snapshot remains after later transfers.
	var current_team_ids: Array = current_team_friend_ids(career,"you")
	var current_team_tag := str(career.get("pro_career",{}).get("contract",{}).get("tag",""))
	for id in current_team_ids:
		if _blocked(s,id):
			continue
		Dialogue.sync_team_status(career,s,id,true,current_team_tag)
		if not s["team_friends"].has(id):
			s["team_friends"].append(id)
		if not s["friends"].has(id):
			s["friends"].append(id)
		# A pending friend request becomes redundant when the roster itself creates
		# the friendship. Resolve it once so it cannot later append a duplicate link.
		var team_request: Variant = s["friend_requests"].get(id,{})
		if team_request is Dictionary and str(team_request.get("status","")) in ["PENDING","INCOMING"]:
			team_request["status"] = "ACCEPTED"
			team_request["resolved"] = day
			team_request["reason"] = "TEAMMATE"
			s["friend_requests"][id] = team_request
	# A transfer ends the shared roster spell, not the friendship itself.
	# Record the departure once; old team snapshots remain in the friends list.
	for raw_former in s["team_friends"].duplicate():
		var former_id := str(raw_former)
		if former_id.is_empty() or former_id == "you" or current_team_ids.has(former_id) or not s["friends"].has(former_id) or _blocked(s,former_id):
			continue
		Dialogue.sync_team_status(career,s,former_id,false)
	# Older saved snapshots are also restored after transfer.
	for raw in s["team_friends"].duplicate():
		var id := str(raw)
		if id.is_empty() or id == "you" or _blocked(s,id):
			continue
		if not s["friends"].has(id):
			s["friends"].append(id)
		# The roster link is immediate; it does not wait for an NPC request roll.
		if not s["friend_links"].get(id,{}) is Dictionary or s["friend_links"].get(id,{}).is_empty():
			s["friend_links"][id] = Dialogue.new_friend_link(career,s,id,"LEGACY_TEAMMATE")
		if not current_team_ids.has(id):
			Dialogue.sync_team_status(career,s,id,false)
		var saved_request: Variant = s["friend_requests"].get(id,{})
		if saved_request is Dictionary and str(saved_request.get("status","")) in ["PENDING","INCOMING"]:
			saved_request["status"] = "ACCEPTED"
			saved_request["resolved"] = day
			saved_request["reason"] = "TEAMMATE"
			s["friend_requests"][id] = saved_request
	# Repair missing legacy links once, without restarting existing friendship dates.
	for raw in s["friends"]:
		var id := str(raw)
		if not s["friend_links"].get(id,{}) is Dictionary or s["friend_links"].get(id,{}).is_empty():
			s["friend_links"][id] = Dialogue.new_friend_link(career,s,id,"STARTER" if id in STARTER_FRIENDS else "ESTABLISHED")
		var link: Dictionary = s["friend_links"][id]
		if not link.has("matches_at_start"):
			link["matches_at_start"] = 0
		if not link.has("day"):
			link["day"] = day
	if int(s["request_day"]) != day:
		s["request_day"] = day
		s["request_count"] = 0
	if int(s["social_offer_day"]) != day:
		s["social_offer_day"] = day
		s["social_offer_count"] = 0
	_resolve_requests(career,s,day)
	# Old saves can contain duplicate friend IDs from overlapping requests and
	# roster migration. Normalize once here so every UI/count uses one entry.
	s["friends"] = _clean_friend_ids(s["friends"])
	s["team_friends"] = _clean_friend_ids(s["team_friends"])
	_review_friendships(career,s,day)
	return s

# UI reads one normalized state for the whole list instead of running
# migration/request resolution once per contact.
static func is_friend_in(career: Dictionary,s: Dictionary,id: String) -> bool:
	return (id in s["friends"] or _current_team_mate(career,id)) and not _blocked(s,id)

static func is_friend(career: Dictionary, id: String) -> bool:
	return is_friend_in(career,social(career),id)

static func is_blocked(career: Dictionary, id: String) -> bool:
	return _blocked(social(career),id)

static func is_muted(career: Dictionary, id: String) -> bool:
	return id in social(career)["muted"]

static func queue_hour(career: Dictionary) -> int:
	if career.get("calendar", {}) is Dictionary and career.get("calendar", {}).has("minute"):
		return clampi(floori(float(career["calendar"]["minute"]) / 60.0), 0, 23)
	return clampi(int(social(career)["queue_hour"]), 0, 23)
