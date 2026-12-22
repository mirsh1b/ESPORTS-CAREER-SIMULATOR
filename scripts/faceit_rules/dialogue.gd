extends "res://scripts/faceit_rules/common.gd"

const Friends = preload("res://scripts/faceit_rules/friends.gd")
const Parties = preload("res://scripts/faceit_rules/parties.gd")
const Presence = preload("res://scripts/faceit_rules/presence.gd")
const Social = preload("res://scripts/faceit_rules/social.gd")

# A chat invitation goes through the same admission/consent model as the
# normal invite button. Temporary guest permission is rolled back on failure.
static func chat_party(c: Dictionary,id: String,party: Array) -> String:
	if not Presence.can_message(c,id):
		return "COMMUNICATION RESTRICTED"
	if id in party:
		return "ALREADY IN PARTY"
	var status := Presence.presence(c,id)
	if status not in ["ONLINE",SharedQueue.STATUS]:
		return status
	if party.size()>=PARTY_LIMIT:
		return "PARTY FULL"
	var s := Social.social(c)
	var cold: bool = not id in s["friends"] and not s["requeue_until"].has(id)
	var candidate := party.duplicate()
	candidate.append(id)
	if cold:
		s["requeue_until"][id] = Dialogue.minute(c)+180
	var reason := Parties.validate_party(c,candidate)
	if reason.is_empty():
		reason = Parties.request_party(c,id,true,false,false,cold)
	if reason=="PARTY INVITATION ACCEPTED":
		SharedQueue.leave(c,id,Dialogue.minute(c))
		party.append(id)
		s["invites"].erase(id)
		s["invite_expiry"].erase(id)
		s["requeue_offers"].erase(id)
		return reason
	if cold:
		s["requeue_until"].erase(id)
	return reason

static func send_message(c: Dictionary,id: String,value: String,party: Array = [],npc_led: bool=false) -> bool:
	# The action recognizer and stored message must inspect the same text.
	value=value.strip_edges().left(300)
	if value.is_empty() or not Presence.can_message(c,id):
		return false
	var status := Presence.presence(c,id,party)
	var s := Social.social(c)
	var was_friend: bool = id in s["friends"]
	var context := Social.inbox_context(c,s,id)
	var action := {}
	if not load("res://scripts/link_faceit_connections.gd").is_faceit_request(value) and Dialogue.can_chat_action(c,s,id,status,context) and Dialogue.Chat.topic(value) not in ["INSULT","APOLOGY"]:
		if Dialogue.Chat.Situations.party_intent(value):
			action = {"type":"PARTY","result":"Ты не капитан этой пати." if npc_led else chat_party(c,id,party)}
		elif Dialogue.Chat.Situations.friend_intent(value):
			action = {"type":"FRIEND","result":Friends.request_friend(c,id)}
	var sent := Dialogue.send_text(c,s,id,value,status,Presence.presence_detail(c,id,status),float(context["authority"]),action,context)
	if was_friend and not id in s["friends"]:
		party.erase(id)
	return sent

static func visible_chat(career: Dictionary, team: Array, line: String) -> bool:
	for p in team:
		var id := str(p["id"])
		if id != "you" and line.begins_with(str(p["name"]) + ":"):
			return not Social.is_muted(career, id) and not Social.is_blocked(career, id) and personality(id) != "SILENT"
	return true

# A standout opponent can become a teammate, a sparring rival, or simply
# send praise. One reaction per match and the existing daily social budget.
# A rare actual inbox message after a completed game, respecting account limits.
static func maybe_special_match_message(c: Dictionary,result: Dictionary,impression: Dictionary,rng: RandomNumberGenerator) -> Dictionary:
	if not Accounts.signed_in(c) or result.get("rounds",[]).size()<12: return {}
	var s := Social.social(c)
	var id := Special.ID
	var day := int(c.get("day",1))
	if _blocked(s,id) or id in s["muted"] or int(s["social_offer_count"])>=2 or day<int(s["opponent_contact_until"].get(id,0)): return {}
	var lobby: Dictionary=result.get("lobby",{})
	var enemy := false
	var met := false
	for p in lobby.get("theirs",[]):
		if str(p.get("id",""))==id:
			enemy=true
			met=true
			break
	if not met:
		for p in lobby.get("ours",[]):
			if str(p.get("id",""))==id:
				met=true
				break
	if not met: return {}
	var won := bool(result.get("won",false))
	var strong := float(impression.get("impact",0.0))>=0.65
	var chance := (0.32 if not won else 0.18) if enemy else 0.10
	if strong and enemy: chance=maxf(chance,0.38)
	if rng.randf()>=chance: return {}
	var topic: String
	if enemy:
		topic="RESPECT" if strong else ("ENEMY_LOSS" if won else "ENEMY_WIN")
	else:
		topic="ALLY_WIN" if won else "ALLY_LOSS"
	var message := Dialogue.emit(c,s,id,"PRAISE" if strong else ("WIN" if (won != enemy) else "LOSS"),"SPECIAL_MATCH")
	if message.is_empty(): return {}
	message["reply"]=Special.match_voice(topic,rng.randi())
	message["reaction_kind"]="MESSAGE"
	var thread: Array=s["dm_threads"].get(id,[])
	thread.push_front(message.duplicate(true))
	while thread.size()>60: thread.pop_back()
	s["dm_threads"][id]=thread
	s["opponent_contact_until"][id]=day+Special.MATCH_MESSAGE_COOLDOWN
	s["social_offer_count"]=int(s["social_offer_count"])+1
	s["last_invite_day"]=day
	return {"id":id,"type":"MESSAGE","reason":"MATCH REACTION"}

static func maybe_opponent_reaction(c: Dictionary,result: Dictionary,impression: Dictionary,rng: RandomNumberGenerator) -> Dictionary:
	if not Accounts.signed_in(c): return {}
	var stats := OpponentReactions.standout(result)
	if stats.is_empty(): return {}
	var s := Social.social(c)
	if int(s["social_offer_count"])>=2: return {}
	var day := int(c.get("day",1))
	var candidates: Array = []
	for enemy in result.get("lobby",{}).get("theirs",[]):
		var id := str(enemy.get("id",""))
		var p := contact_profile(c,id)
		if id.is_empty() or id=="you" or p.is_empty() or p.has("retired_day") or _blocked(s,id) or id in s["muted"] or Moderation.banned(c,id,day) or day<int(s["opponent_contact_until"].get(id,0)) or day<int(s["invite_cooldown"].get(id,0)) or id in s["invites"] or s["duel_offers"].has(id): continue
		var b := Dialogue.bond(s,id)
		var traits := Dialogue.traits(id)
		var duels := int(impression.get("duel_wins",{}).get(id,0))
		var interest := clampf(0.035+maxf(0.0,float(impression.get("impact",0.0)))*0.065+minf(0.12,duels*0.022)+float(traits["sociability"])*0.0007+(0.055 if stats["exceptional"] else 0.0)-float(b["tension"])*0.0015,0.0,0.32)
		if Special.is_identity(Accounts.owner_id(id)): interest*=0.70
		if interest<=0.0: continue
		candidates.append({"id":id,"weight":interest,"duels":duels})
	if candidates.is_empty(): return {}
	var total := 0.0
	for entry in candidates: total+=float(entry["weight"])
	if rng.randf()>=minf(0.55,total): return {}
	var pick := rng.randf()*total
	var target: Dictionary = candidates[-1]
	for entry in candidates:
		pick-=float(entry["weight"])
		if pick<=0.0: target=entry; break
	var id := str(target["id"])
	var p := contact_profile(c,id)
	var b := Dialogue.bond(s,id)
	var tone := OpponentReactions.tone(Dialogue.style(id))
	var compatible := party_rating_compatible(c,p) or mixed_friend_day(c,s,id)
	var party_ok: bool = compatible and int(b["trust"])>20 and int(b["tension"])<55 and s["invites"].size()<3
	var duel_ok: bool = Accounts.owner_id(id)==id and s["duel_offers"].size()<2 and int(stats["kills"])>=(25 if MatchFormat.version_of(result)>=MatchFormat.CURRENT else 20) and float(stats["kpr"])>=0.95 and int(b["tension"])<75
	var duel_chance := 0.22+0.12*tone+minf(0.15,float(target["duels"])*0.025)
	if Special.is_identity(id):
		duel_chance=0.68
		party_ok=party_ok and float(b["trust"])>=85.0
	var roll := rng.randf()
	var kind := "DUEL" if duel_ok and roll<duel_chance else ("PARTY" if party_ok and roll<0.88 else "MESSAGE")
	var variant := tone*512+rng.randi_range(0,511)
	var reply := {"ru":OpponentReactions.render(kind,variant,"ru"),"en":OpponentReactions.render(kind,variant,"en")}
	if Special.is_identity(id) and kind!="PARTY": reply=Special.match_voice("DUEL" if kind=="DUEL" else "RESPECT",variant)
	var message := Dialogue.emit(c,s,id,"PRAISE","OPPONENT_MATCH")
	if message.is_empty(): return {}
	message["reply"]=reply
	message["reaction_kind"]=kind
	message["reaction_variant"]=variant
	var thread: Array = s["dm_threads"].get(id,[])
	thread.push_front(message.duplicate(true))
	while thread.size()>60: thread.pop_back()
	s["dm_threads"][id]=thread
	# A reply is an actual message in the inbox, not a random chat bubble.
	s["opponent_contact_until"][id]=day+3
	s["social_offer_count"]=int(s["social_offer_count"])+1
	s["last_invite_day"]=day
	if kind=="PARTY":
		s["invites"].append(id)
		s["invite_expiry"][id]=day+1
		s["opponent_party_offers"][id]={"day":day,"kills":stats["kills"],"rating":stats["rating"]}
		if not id in s["friends"]: s["requeue_offers"][id]=day
	elif kind=="DUEL":
		s["duel_offers"][id]={"day":day,"expires":day+2,"mode":"RIFLE","kills":stats["kills"],"rating":stats["rating"]}
	return {"id":id,"type":kind,"reason":"RESPECTS YOU AS AN OPPONENT"}

# Explicitly record the NPC response instead of silently dropping a challenge.
static func conflict_duel(c: Dictionary,id: String,round_no: int,willing: bool) -> Dictionary:
	var s := Social.social(c)
	var day := int(c.get("day",1))
	var answer := {"id":id,"round":round_no,"day":day,"status":"UNAVAILABLE","expires":day+2}
	var p := Accounts.owner(c,id)
	if id.is_empty() or id=="you" or Accounts.owner_id(id)!=id or p.is_empty() or p.has("retired_day") or _blocked(s,id) or id in s["muted"] or Moderation.banned(c,id,day):
		return answer
	if s["duel_offers"].has(id):
		answer["status"]="ACCEPTED"
		answer["expires"]=int(s["duel_offers"][id].get("expires",day+2))
		return answer
	if not willing:
		answer["status"]="REFUSED"
		return answer
	if s["duel_offers"].size()>=2:
		answer["status"]="LIMIT"
		return answer
	s["duel_offers"][id]={"day":day,"expires":day+2,"mode":"RIFLE","kills":0,"rating":0.0,"source":"MATCH_CONFLICT"}
	answer["status"]="ACCEPTED"
	return answer

static func close_duel_offer(c: Dictionary,id: String,outcome: String) -> void:
	var s := Social.social(c)
	if not s["duel_offers"].has(id): return
	s["duel_offers"].erase(id)
	_mark_duel_outcome(c,id,outcome)

static func duel_offer_reason(c: Dictionary,id: String) -> String:
	var s := Social.social(c)
	if not Accounts.signed_in(c) or not s["duel_offers"].has(id): return "INVITATION EXPIRED"
	var p := contact_profile(c,id)
	var day := int(c.get("day",1))
	if p.is_empty() or p.has("retired_day") or _blocked(s,id) or id in s["muted"] or Moderation.banned(c,id,day): return "PLAYER UNAVAILABLE"
	if Presence.presence(c,id) not in ["ONLINE","TRAINING"]: return "PLAYER UNAVAILABLE"
	if not Activity.can_train_aim(c,p,day,int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60))): return "PLAYER UNAVAILABLE"
	return ""

static func decline_duel_offer(c: Dictionary,id: String) -> bool:
	var s := Social.social(c)
	if not s["duel_offers"].has(id): return false
	close_duel_offer(c,id,"CANCELLED")
	s["opponent_contact_until"][id]=int(c.get("day",1))+5
	return true
