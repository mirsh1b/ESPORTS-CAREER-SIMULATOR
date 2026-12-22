extends "res://scripts/faceit_rules/common.gd"

const Friends = preload("res://scripts/faceit_rules/friends.gd")
const Parties = preload("res://scripts/faceit_rules/parties.gd")
const Presence = preload("res://scripts/faceit_rules/presence.gd")
const Social = preload("res://scripts/faceit_rules/social.gd")

static func maybe_invite(career: Dictionary, id: String, won: bool, rng: RandomNumberGenerator, rival: bool = false) -> void:
	var s := Social.social(career)
	var day := int(career["day"])
	if _blocked(s,id) or id in s["muted"] or int(s["social_offer_count"]) >= 2 or day < int(s["invite_cooldown"].get(id,0)) or s["duel_offers"].has(id) or day<int(s["opponent_contact_until"].get(id,0)):
		return
	var current := Social._memory(career,s,id)
	var interest := Social._interest(career,s,id)
	var kind := personality(id)
	var chance := clampf(interest*0.14 + maxf(0.0,current)*0.18 + (0.025 if won else 0.0),0.0,0.36)
	if kind == "TOXIC":
		chance *= 0.6
	if rival:
		chance *= 0.22
	if Special.is_identity(Accounts.owner_id(id)): chance*=0.12
	var friend: bool = id in s["friends"]
	# Good games can produce a play-again offer before either side adds a friend.
	var p := contact_profile(career,id)
	var compatible: bool = not p.is_empty() and (party_rating_compatible(career,p) or mixed_friend_day(career,s,id))
	var bond := Dialogue.bond(s,id)
	var can_requeue: bool = Presence.presence(career,id) in ["ONLINE","ON BREAK"] and not rival and compatible and int(bond["trust"]) > 20 and int(bond["tension"]) < 80 and not id in s["invites"] and s["invites"].size() < 3 and (friend or current >= 0.28 or Respect.score(career,{},-1,true)>=55.0)
	if can_requeue and rng.randf() < chance*(1.15 if friend else 0.75):
		s["invites"].append(id)
		s["invite_expiry"][id] = day+1
		if not friend:
			s["requeue_offers"][id] = day
		s["social_offer_count"] = int(s["social_offer_count"])+1
		s["last_invite_day"] = day
		return
	if friend:
		return
	var open_incoming := 0
	for request in s["friend_requests"].values():
		open_incoming += int(request.get("status","") == "INCOMING")
	var status := str(s["friend_requests"].get(id,{}).get("status",""))
	if open_incoming < 3 and status not in ["PENDING","INCOMING"] and day >= int(s["friend_cooldown"].get(id,0)) and Social._friend_reason(career,s,id).is_empty() and rng.randf() < chance*minf(1.0,interest*2.0):
		s["friend_requests"][id] = {"status":"INCOMING","direction":"IN","sent":day,"sent_minute":Dialogue.minute(career),"due":day+3,"reason":Friends.impression_label(career,id)}
		s["social_offer_count"] = int(s["social_offer_count"])+1
		s["last_invite_day"] = day

# A normal free-time invitation, not a post-match event. Use actual presence,
# real party rules, a single weighted roll and saved cooldowns.
static func process_reciprocal_invite(c: Dictionary,party: Array = []) -> bool:
	if not Accounts.signed_in(c) or party.size()>=PARTY_LIMIT: return false
	var s := Social.social(c)
	var now := Dialogue.minute(c)
	var day := int(c.get("day",1))
	if now-int(s["reciprocal_tick"])<Reciprocity.MIN_INTERVAL or int(s["reciprocal_day"])==day:
		return false
	s["reciprocal_tick"]=now
	if int(s["social_offer_count"])>=2 or s["invites"].size()>=3: return false
	var owners := {}
	for member in party: owners[Accounts.owner_id(str(member))]=true
	var candidates: Array = s["friends"].duplicate()
	candidates.sort()
	var weighted: Array = []
	var total := 0.0
	var live := live_owners(c)
	for raw in candidates:
		var id := str(raw)
		if _blocked(s,id) or id in s["muted"] or id in s["invites"] or owners.has(Accounts.owner_id(id)) or day<int(s["invite_cooldown"].get(id,0)):
			continue
		var chance := Reciprocity.chance(s,id,day,Dialogue.bond(s,id),float(Dialogue.traits(id)["sociability"]))
		if Special.is_identity(Accounts.owner_id(id)): chance*=0.12
		if chance<=0.0: continue
		if Presence.presence(c,id,party,live) not in ["ONLINE",SharedQueue.STATUS]: continue
		var proposed := party.duplicate()
		proposed.append(id)
		if not Parties.validate_party(c,proposed).is_empty(): continue
		weighted.append([id,chance])
		total+=chance
	if weighted.is_empty(): return false
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/reciprocal-party-v1" % [Accounts.active_id(c),floori(float(now)/Reciprocity.MIN_INTERVAL)]).hash()
	if rng.randf()>=minf(0.35,total): return false
	var selected := rng.randf()*total
	var target := str(weighted[-1][0])
	for entry in weighted:
		selected-=float(entry[1])
		if selected<=0.0:
			target=str(entry[0])
			break
	s["invites"].append(target)
	s["invite_expiry"][target]=day+1
	s["invite_cooldown"][target]=day+3
	s["reciprocal_offers"][target]=now
	s["reciprocal_day"]=day
	s["social_offer_count"]=int(s["social_offer_count"])+1
	s["last_invite_day"]=day
	Reciprocity.record(s,target,"incoming",day)
	return true

static func consume_invite(career: Dictionary, id: String, accept: bool, room_available: bool) -> bool:
	var s := Social.social(career)
	if not id in s["invites"] or (accept and (not room_available or not Parties.party_accept_reason(career,id).is_empty())):
		return false
	if accept and not id in s["friends"]:
		s["requeue_until"][id] = Dialogue.minute(career)+180
	s["invites"].erase(id)
	s["invite_expiry"].erase(id)
	s["requeue_offers"].erase(id)
	s["opponent_party_offers"].erase(id)
	var reciprocal: bool = s["reciprocal_offers"].has(id)
	s["reciprocal_offers"].erase(id)
	if id in s["friends"]:
		Reciprocity.record(s,id,"accepted" if accept else "declined",int(career["day"]))
	s["invite_cooldown"][id] = int(career["day"]) + ((2 if accept else 4) if reciprocal else (1 if accept else 3))
	return true

static func can_rate(career: Dictionary, id: String) -> bool:
	var s := Social.social(career)
	var record: Dictionary = s["shared_matches"].get(id, {})
	return int(record.get("played", 0)) > int(s["commendations"].get(id, {}).get("last_played", 0))

static func rate_teammate(career: Dictionary, id: String, positive: bool) -> bool:
	if not can_rate(career, id):
		return false
	var s := Social.social(career)
	var votes: Dictionary = s["commendations"].get(id, {})
	var key := "positive" if positive else "negative"
	votes[key] = int(votes.get(key, 0)) + 1
	votes["last_played"] = int(s["shared_matches"][id]["played"])
	s["commendations"][id] = votes
	return true

static func community_rank(points: int) -> String:
	return "CORE MEMBER" if points >= 100 else ("REGULAR" if points >= 30 else "NEW MEMBER")

# Direct DM duels count as familiarity, never as FACEIT matches or friendship.
# At most one unsolicited offer attempt per week; existing social limits apply.
static func record_dm_encounters(c: Dictionary,encounters: Dictionary) -> void:
	if not Accounts.signed_in(c):
		return
	var s := Social.social(c)
	var day := int(c.get("day",1))
	var known: Dictionary = s["dm_encounters"]
	var candidate := ""
	var best := 0.0
	for id in encounters:
		if not encounters[id] is Dictionary or _blocked(s,str(id)) or id in s["muted"] or contact_profile(c,str(id)).is_empty():
			continue
		var e: Dictionary = encounters[id]
		var wins := maxi(0,int(e.get("wins",0)))
		var losses := maxi(0,int(e.get("losses",0)))
		if wins+losses<8:
			continue
		var contact: Dictionary = known.get(id,{"days":0,"wins":0,"losses":0,"last_day":-1})
		contact["wins"] = int(contact.get("wins",0))+wins
		contact["losses"] = int(contact.get("losses",0))+losses
		if int(contact.get("last_day",-1))!=day:
			contact["days"] = int(contact.get("days",0))+1
		contact["last_day"] = day
		known[id] = contact
		var rate := float(wins)/float(wins+losses)
		var person := contact_profile(c,str(id))
		var professional := Activity.category(person) in Activity.PRO_KINDS
		var familiar := int(contact["days"])>=3 and int(contact["wins"])+int(contact["losses"])>=30
		var friend_or_eligible: bool = id in s["friends"] or Social._friend_reason(c,s,str(id)).is_empty()
		if familiar and wins>=5 and rate>=0.45 and friend_or_eligible and int(contact.get("last_offer",-10000))<=day-30:
			var score := rate+minf(0.2,float(contact["days"])*0.02)+(0.10 if professional else 0.0)
			if score>best:
				best = score
				candidate = str(id)
	while known.size()>512:
		var oldest := ""
		for id in known:
			if oldest.is_empty() or int(known[id].get("last_day",0))<int(known[oldest].get("last_day",0)):
				oldest = str(id)
		known.erase(oldest)
	if candidate.is_empty() or day-int(s["dm_offer_day"])<14 or not s["dm_pending_offer"].is_empty():
		return
	s["dm_offer_day"] = day
	var previous := Social._memory(c,s,candidate)
	if previous>=0.0 and previous<0.24:
		s["impressions"][candidate] = {"day":day,"impact":0.24,"reason":"RESPECTS YOU AS AN OPPONENT","last_rating":1.0}
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/dm-encounter/%d"%[candidate,day]).hash()
	known[candidate]["last_offer"] = day
	# Very rare attempt, on a fixed two-week cooldown, shared with the
	# normal daily social cap. No reroll from opening the screen.
	var chance := clampf(0.015+Social._interest(c,s,candidate)*0.065,0.015,0.08)
	if rng.randf()<chance:
		s["dm_pending_offer"] = {"id":candidate,"day":day,"expires":day+3}

# Execute only after the actual calendar/presence update. A party invitation
# cannot be accepted while the person is still in DM or busy with a club.
static func process_dm_offer(c: Dictionary) -> void:
	if not Accounts.signed_in(c):
		return
	if c.get("faceit_social",{}).get("dm_pending_offer",{}).is_empty():
		return
	var s := Social.social(c)
	var pending: Dictionary = s["dm_pending_offer"]
	var day := int(c.get("day",1))
	var id := str(pending.get("id",""))
	if day>=int(pending.get("expires",0)) or _blocked(s,id) or id in s["muted"] or contact_profile(c,id).is_empty():
		s["dm_pending_offer"] = {}
		return
	if int(s["social_offer_count"])>=2 or int(s["invite_cooldown"].get(id,0))>day:
		return
	if id in s["friends"]:
		if not Parties.party_invite_reason(c,id).is_empty() or id in s["invites"] or s["invites"].size()>=3:
			return
		s["invites"].append(id)
		s["invite_expiry"][id] = day+1
	else:
		var open := 0
		for request in s["friend_requests"].values():
			open += int(request.get("status","")=="INCOMING")
		var status := str(s["friend_requests"].get(id,{}).get("status",""))
		if open>=3 or status in ["PENDING","INCOMING"] or int(s["friend_cooldown"].get(id,0))>day or not Social._friend_reason(c,s,id).is_empty():
			return
		s["friend_requests"][id] = {"status":"INCOMING","direction":"IN","sent":day,"sent_minute":Dialogue.minute(c),"due":day+3,"reason":"RESPECTS YOU AS AN OPPONENT"}
	s["social_offer_count"] = int(s["social_offer_count"])+1
	s["last_invite_day"] = day
	s["dm_pending_offer"] = {}
