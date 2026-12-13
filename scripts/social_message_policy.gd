extends RefCounted

# Read-only decision over a bounded newest-first chat history. Offline replies
# represent a rare mobile check; sleep and live matches never auto-reply.
static func recent_count(history: Array, now: int) -> int:
	var count := 0
	for entry in history:
		if now-int(entry.get("minute",now))>15:
			break
		if entry.get("source","")=="PLAYER":
			count += 1
	return count

# Public inbox attention is separate from matchmaking and friendship.
static func attention_chance(context: Dictionary, relation: Dictionary) -> float:
	if context.is_empty() or bool(context.get("friend",false)):
		return 1.0
	var fame := float(context.get("target_respect",0.0))
	var authority := float(context.get("authority",0.0))
	var sender_elo := int(context.get("sender_elo",650))
	var gap := maxi(0,int(context.get("target_elo",650))-sender_elo)
	var shared := int(context.get("encounters",0))
	var pro := bool(context.get("professional",false))
	if shared==0 and (fame>=65.0 or pro) and sender_elo<1200 and authority<15.0:
		return 0.0
	var chance := 0.68+float(context.get("sociability",50))*0.002+float(context.get("patience",50))*0.0007-fame*0.006-float(gap)*0.00022+authority*0.004
	if pro:
		chance -= 0.12
	if shared>0:
		chance += minf(0.35,float(shared)*0.06)+(float(relation.get("trust",40))-40.0)*0.003
	if shared==0 and fame>=65.0 and authority<25.0:
		chance = minf(chance,0.015)
	return clampf(chance-float(relation.get("tension",0))*0.004,0.0,0.98)

static func has_attention(id: String, now: int, relation: Dictionary, context: Dictionary) -> bool:
	var chance := attention_chance(context,relation)
	if chance>=1.0:
		return true
	if chance<=0.0:
		return false
	# Stable daily inbox selection; message spam cannot reroll attention.
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%s/%d/inbox-v2" % [str(context.get("sender_account","main")),id,floori(float(now)/1440.0)]).hash()
	return rng.randf()<chance

static func allow_reply(id: String, status: String, now: int, history: Array, relation: Dictionary, context: Dictionary = {}, attention_granted: bool = false) -> bool:
	if now<int(relation.get("silence_until",-1)) or recent_count(history,now)>=4 or (not attention_granted and not has_attention(id,now,relation,context)):
		return false
	if status in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
		return true
	if status in ["SLEEPING","IN MATCH","IN TOURNAMENT","TEAM MATCH DAY","TEAM PRACTICE","DEATHMATCH","AIM DUEL","PLAYER BUSY","RETIRED","BANNED"]:
		return false
	# One busy reply per hour at most, with no reroll on every message.
	for entry in history:
		if now-int(entry.get("minute",now))>=60:
			break
		if entry.get("source","")=="DIRECT" and entry.has("reply"):
			return false
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/mobile-reply-v1" % [id,floori(float(now)/60.0)]).hash()
	var chance := 0.08 if status=="OFFLINE" else (0.04 if status in ["IN TOURNAMENT","TEAM MATCH DAY","TEAM PRACTICE","PREPARING FOR TOURNAMENT"] else 0.12)
	if bool(context.get("friend",false)) and bool(context.get("friend_active",false)):
		var level := clampi(int(context.get("friend_level",1)),1,4)
		# Still rare during work or a professional event; never during matches/sleep.
		chance *= float([1.0,1.0,1.3,1.8,2.4][level])
	return rng.randf()<chance

# Inbox attention was decided when the message was sent; waiting cannot
# reroll popularity. Breaks and recovery are genuine opportunities to read.
static func allow_deferred_reply(id: String,status: String,now: int,history: Array,relation: Dictionary,context: Dictionary) -> bool:
	if now<int(relation.get("silence_until",-1)) or recent_count(history,now)>=4: return false
	if status in ["SLEEPING","IN MATCH","IN TOURNAMENT","TEAM MATCH DAY","DEATHMATCH","AIM DUEL","PLAYER BUSY","RETIRED","BANNED"]: return false
	if status in ["ON BREAK","RECOVERING","DAY OFF","FACEIT LIMIT REACHED","WEEKLY FACEIT LIMIT"]: return true
	return allow_reply(id,status,now,history,relation,context,true)

static func _normalize(value: String) -> String:
	var text := value.to_lower().strip_edges()
	for ch in [".",",","!","?",":",";","—","-","(",")","…"]: text=text.replace(ch," ")
	return " ".join(text.split(" ",false))

static func recently_replied(history: Array, answer: Dictionary) -> bool:
	var checked := 0
	var fresh_text: Dictionary={}
	var fresh_core: Dictionary={}
	for lang in ["ru","en"]:
		fresh_text[lang]=_normalize(str(answer.get(lang,"")))
		fresh_core[lang]=_normalize(str(answer.get("core_"+lang,answer.get(lang,""))))
	for entry in history:
		if entry.get("source","")!="DIRECT" or not entry.has("reply"):
			continue
		var legacy: Variant=entry["reply"]
		if not legacy is Dictionary and not legacy is String: continue
		var previous: Dictionary=legacy if legacy is Dictionary else {"ru":legacy}
		for lang in ["ru","en"]:
			var old := _normalize(str(previous.get(lang,"")))
			var fresh: String=fresh_text[lang]
			if fresh.is_empty() or old.is_empty(): continue
			if old==fresh: return true
			var core: String=fresh_core[lang]
			var old_core := _normalize(str(previous.get("core_"+lang,"")))
			# Also detect a repeated substantive answer in legacy replies that
			# had a fixed voice/status prefix or a generic follow-up appended.
			if not core.is_empty() and (core==old_core or (core.length()>=16 and (" "+old+" ").contains(" "+core+" "))): return true
		checked += 1
		if checked>=3: break
	return false

# Three messages in fifteen minutes are free. Further flooding erodes the
# relationship, more strongly for impatient NPCs. Return true on a falling out.
static func penalize_spam(relation: Dictionary, count: int, patience: int, friend: bool, can_see: bool, friend_level: int = 1) -> bool:
	if count>=3:
		var extra := 2 if patience<45 else 0
		relation["trust"] = clampi(int(relation.get("trust",40))-4-extra,0,100)
		relation["tension"] = clampi(int(relation.get("tension",0))+9+extra,0,100)
	if not friend or not can_see:
		return false
	var extra_patience := clampi(friend_level-2,0,2)
	var limit := (6 if patience<45 else 9)+extra_patience
	return int(relation.get("tension",0))>=55+extra_patience*8 and (count>=limit or int(relation.get("trust",40))<=15)

static func end_friendship(s: Dictionary, id: String, now: int, relation: Dictionary) -> void:
	var day := floori(float(now)/1440.0)+1
	s["friends"].erase(id)
	s["invites"].erase(id)
	for key in ["friend_links","invite_expiry","requeue_offers","requeue_until","party_cooldown"]:
		s[key].erase(id)
	s["friend_requests"][id] = {"status":"FRIENDSHIP ENDED","resolved":day,"due":day,"reason":"MESSAGE SPAM"}
	s["friend_cooldown"][id] = day+7
	relation["silence_until"] = now+7*1440
