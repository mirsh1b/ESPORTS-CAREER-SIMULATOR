extends RefCounted

# A recommendation is an introduction to an existing person, not a new NPC,
# a free contract or a bypass of the ordinary FACEIT queue.
const Rules = preload("res://scripts/faceit_rules.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Parties = preload("res://scripts/npc_parties.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Schema = preload("res://scripts/save_schema.gd")
const SPONSOR_COOLDOWN := 30
const CLUB_COOLDOWN := 60

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("career_network",{}) if c.get("career_network",{}) is Dictionary else {}
	Schema.fill(s,{"last_day":0,"next_day":1,"sponsor_until":{},"club_until":{},"target_until":{},"mix":{},"introduced":0,"mix_invites":0,"mix_joined":0,"trial_referrals":0})
	c["career_network"] = s
	return s

static func valid_person(c: Dictionary,s: Dictionary,id: String) -> bool:
	if id.is_empty() or id=="you" or Accounts.owner_id(id)!=id or id in s.get("blocked",[]) or id in s.get("muted",[]) or Moderation.banned(c,id):
		return false
	var p := Accounts.owner(c,id)
	return not p.is_empty() and not p.has("retired_day") and not bool(p.get("retired",false)) and not c.get("npc_generations",{}).get("retired",{}).has(id)

static func sponsor_ready(c: Dictionary,s: Dictionary,id: String) -> bool:
	if not valid_person(c,s,id):
		return false
	var h := Dialogue.friendship(c,s,id)
	var b := Dialogue.bond(s,id)
	return bool(h["active"]) and int(h["level"])>=3 and int(b["trust"])>=65 and int(b["tension"])<25

static func contacts(c: Dictionary,s: Dictionary,sponsor: String) -> Array:
	var result: Array = []
	if not sponsor_ready(c,s,sponsor):
		return result
	var p := Accounts.owner(c,sponsor)
	var life: Dictionary = p.get("career_life",{})
	var candidates: Array = life.get("relations",{}).keys()
	for id in life.get("social_bonds",{}).keys():
		if not candidates.has(id):
			candidates.append(id)
	var tag := str(life.get("club",""))
	if not tag.is_empty():
		for entry in c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("roster",[]):
			if entry is Dictionary and not candidates.has(str(entry.get("id",""))):
				candidates.append(str(entry["id"]))
	for raw in candidates:
		var id := str(raw)
		if id==sponsor or not valid_person(c,s,id):
			continue
		var other := Accounts.owner(c,id)
		if Parties.friends(p,other) and Parties.friends(other,p) and Parties.compatible(p,other) and Parties.compatible(other,p):
			result.append(id)
	result.sort()
	return result

static func referral_ready(report: Dictionary,exposure: int,skill: float,tier: int,professionalism: float) -> bool:
	if tier<0 or tier>2:
		return false
	# At most four scouting points of leeway, never waive experience,
	# basic skill, recent performances or professionalism.
	return (tier==0 or bool(report.get("hard_gates",false))) and exposure>=(8 if tier==0 else 10) and skill>=float([45,60,75][tier]) and int(report.get("samples",0))>=5 and float(report.get("score",0.0))>=float(report.get("minimum",100.0))-4.0 and float(report.get("factors",{}).get("FORM",0.0))>=61.75 and professionalism>=45.0

static func _remember(c: Dictionary,sponsor: String,kind: String,rng: RandomNumberGenerator) -> void:
	var s := state(c)
	var day := int(c.get("day",1))
	s["next_day"] = day+rng.randi_range(10,18)
	s["sponsor_until"][sponsor] = day+SPONSOR_COOLDOWN
	s[kind] = int(s[kind])+1
	for key in ["sponsor_until","target_until","club_until"]:
		for id in s[key].keys():
			if int(s[key][id])<=day:
				s[key].erase(id)

static func introduce(c: Dictionary,s: Dictionary,sponsor: String,target: String) -> bool:
	var n := state(c)
	var day := int(c.get("day",1))
	if Accounts.active_id(c)!="main" or not target in contacts(c,s,sponsor) or target in s["friends"] or s["friends"].size()>=Rules.FRIEND_LIMIT or day<int(n["target_until"].get(target,0)) or day<int(s["friend_cooldown"].get(target,0)):
		return false
	var existing: Dictionary = s["friend_requests"].get(target,{})
	if existing.get("status","") in ["PENDING","INCOMING"]:
		return false
	var pending := 0
	for request in s["friend_requests"].values():
		if request is Dictionary and request.get("status","")=="INCOMING":
			pending+=1
	if pending>=3:
		return false
	var host := Accounts.owner(c,sponsor)
	var guest := Accounts.owner(c,target)
	var key := "intro:%s:%s:%d"%[sponsor,target,day]
	var request := {"status":"INCOMING","direction":"IN","sent":day,"sent_minute":Dialogue.minute(c),"due":day+7,"reason":"Recommended by "+str(host["name"]),"network_key":key,"recommended_by":sponsor,"recommended_name":str(host["name"])}
	s["friend_requests"][target] = request
	n["target_until"][target] = day+60
	Mail.send(c,key,"INTRO",str(guest["name"]),"NETWORK_INTRO","",target,day+7,-1,request)
	return true

# Requests made through the career network are for an ordinary player-led
# ranked trio, not a reservation in the public NPC-captain directory.
static func _mix_primary(c: Dictionary) -> bool:
	if Accounts.active_id(c)!="main" or not Accounts.signed_in(c): return false
	var slot: Dictionary=Accounts.state(c)["own"].get("main",{})
	return not slot.is_empty() and slot.get("owner","you")=="you" and not bool(slot.get("locked",false)) and not bool(slot.get("darknet_contract",false)) and str(slot.get("account_uid","faceit_you_main"))=="faceit_you_main"

static func _mix_uid(p: Dictionary) -> String:
	var uid: Variant=p.get("faceit_account_uid","faceit_primary_"+str(p.get("id","")))
	return uid if uid is String and uid==uid.strip_edges() else ""

# Old mail has stable NPC IDs but no UID snapshot. Never resolve a slot by
# nickname or open the profile of a replacement owner of a new invitation.
static func mix_member(c: Dictionary,offer: Dictionary,index: int) -> Dictionary:
	var ids: Variant=offer.get("members",[])
	if not ids is Array or index<0 or index>=ids.size(): return {}
	if not ids[index] is String: return {}
	var id:=str(ids[index])
	if not Queue.LFG.active_primary(c,id) or c.get("npc_generations",{}).get("retired",{}).has(id): return {}
	var p:=Accounts.owner(c,id)
	var uid:=_mix_uid(p)
	if uid.is_empty(): return {}
	if offer.has("member_uids"):
		var uids: Variant=offer["member_uids"]
		if not uids is Array or uids.size()!=ids.size() or uids[index]!=uid: return {}
	elif uid!="faceit_primary_"+id:
		# An old letter cannot prove which account occupied a transferred slot.
		return {}
	return Accounts.primary_profile(p)

static func _has_mix_elo(p: Dictionary) -> bool:
	var value: Variant=p.get("elo")
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0

static func create_mix(c: Dictionary,s: Dictionary,sponsor: String,target: String) -> bool:
	var n:=state(c)
	var day:=int(c.get("day",1))
	var previous: Dictionary=n["mix"]
	if not _mix_primary(c) or (previous.get("status","")=="PENDING" and int(previous.get("expires",0))>day) or not target in contacts(c,s,sponsor):
		return false
	var members:=[sponsor,target]
	var pair:={"members":members,"member_uids":[_mix_uid(Accounts.owner(c,sponsor)),_mix_uid(Accounts.owner(c,target))]}
	var host:=mix_member(c,pair,0)
	var guest:=mix_member(c,pair,1)
	if not _has_mix_elo(host) or not _has_mix_elo(guest) or members.size()>Rules.PARTY_LIMIT: return false
	# Keep the network's own safeguards as well as the real trio spread.
	var own:=int(c.get("elo",650))
	var a:=int(host.get("elo",650))
	var b:=int(guest.get("elo",650))
	if absi(b-own)>Rules.party_gap(c) or absi(a-b)>1200: return false
	if absi(a-own)>Rules.party_gap(c) and not Rules.mixed_friend_day(c,s,sponsor): return false
	if not Parties.rating_compatible(mini(own,mini(a,b)),maxi(own,maxi(a,b))):
		for id in members:
			if not Rules._current_team_mate(c,id) and not Rules.mixed_friend_day(c,s,id): return false
	# Availability is intentionally NOT required at midnight.
	var key:="mix:%s:%s:%d"%[sponsor,target,day]
	var invite:={"key":key,"status":"PENDING","sponsor":sponsor,"members":members,
		"names":[str(host["name"]),str(guest["name"])],"member_uids":pair["member_uids"],
		"sent":day,"sent_minute":Dialogue.minute(c),"expires":day+3}
	n["mix"]=invite
	Mail.send(c,key,"MIX",str(host["name"]),"NETWORK_MIX","",key,day+3,-1,invite)
	return true

static func _mix_fail(info: Dictionary,code: String,note: String) -> String:
	info["reason"]=note
	return code

static func _mix_until(at: int,now: int,expiry: int) -> String:
	if at<=now: return ""
	if at>=(expiry-1)*1440: return " до конца срока приглашения"
	var days:=floori(float(at)/1440.0)-floori(float(now)/1440.0)
	var suffix:="" if days==0 else (" завтра" if days==1 else " через %d дн."%days)
	return " до %02d:%02d%s"%[floori(float(posmod(at,1440))/60.0),posmod(at,60),suffix]

static func _mix_availability(c: Dictionary,s: Dictionary,p: Dictionary,ctx: Dictionary) -> String:
	var id:=str(p["id"])
	var day:=int(ctx["day"])
	var now:=int(ctx["now"])
	var expiry:=int(ctx["expiry"])
	if id in s.get("blocked",[]) or id in s.get("muted",[]): return "Общение отключено"
	var payload: Variant=p.get("faceit_account_payload",{})
	var peer: Variant=payload.get("faceit_social",p.get("faceit_social",{})) if payload is Dictionary else {}
	if peer is Dictionary and peer.get("blocked") is Array and "you" in peer["blocked"]: return "Общение недоступно"
	if Moderation.banned(c,id): return "Блокировка FACEIT"
	if ctx["locked"].has(id): return "Уже в другой пати"
	var invite_after:=int(s.get("party_cooldown",{}).get(id,0))
	if invite_after>now: return "Пауза приглашений"+_mix_until(invite_after,now,expiry)
	var cooldown:=Queue.cooldown_remaining(c,id,now)
	if cooldown>0: return "Пауза поиска"+_mix_until(now+cooldown,now,expiry)
	var retry:=int(Rules.npc_party_review(c,id,s).get("until",0))
	if retry>now: return "Временно не играет с тобой"+_mix_until(retry,now,expiry)
	var raw:=Rules.availability_reason(c,id,ctx["live"])
	if not raw.is_empty() or ctx["live"].has(id):
		# Never attribute a hidden account's match or a private schedule to
		# a named public profile. Only report an end time the viewer can see.
		if raw not in ["OFFLINE","IN MATCH","BANNED"] and not Accounts.LinkConsent.npc_connected(p) and p.get("link_faceit_private_uid")!=_mix_uid(p): return "Не в сети"
		var status:=Rules.public_presence(c,id,raw,ctx["public"])
		match status:
			"OFFLINE": return "Не в сети"
			"ON BREAK":
				var ledger: Variant=p.get("npc_activity",{})
				var until:=int(ledger.get("until",0)) if ledger is Dictionary else 0
				return "Перерыв"+_mix_until(until,now,expiry)
			"IN MATCH": return "Уже в матче"
			"INJURED","DEATHMATCH","AIM DUEL","IN TOURNAMENT","TEAM MATCH DAY","PREPARING FOR TOURNAMENT","AT SCHOOL","AT WORK","SLEEPING","STREAMING","RECOVERING","TRAINING","TEAM PRACTICE":
				return Rules.party_departure_label(c,id,status,true)
			_: return "Сейчас занят"
	if id in ctx["reserved"]: return "Сейчас занят"
	var work: Dictionary=c.get("darknet_service",{})
	if work.get("active",{}).get("helper","")==id or work.get("npc_active",{}).has(id) or work.get("npc_helpers",{}).has(id): return "Сейчас занят"
	var diary: Variant=p.get("_npc_account_intents",{})
	var intent: Variant=diary.get(str(day),{}) if diary is Dictionary else {}
	if Queue.queued(c,id) and intent is Dictionary and str(intent.get("account",id))!=id: return "Сейчас занят"
	if not Rules.available(c,id,day,posmod(now,1440)): return "Не свободен на время матча"
	return ""

# One authoritative check produces the action gate and both public status
# rows. Do not retain it across a clock step; acceptance always checks again.
static func mix_reason(c: Dictionary,invite: Dictionary,info: Dictionary={}) -> String:
	info.clear()
	if not _mix_primary(c):
		return _mix_fail(info,"MAIN ACCOUNT REQUIRED","Войди в основной аккаунт FACEIT и вернись к письму.")
	var current: Dictionary=state(c)["mix"]
	var day:=int(c.get("day",1))
	var expires:=int(current.get("expires",0))
	if str(current.get("key","")).is_empty() or current.get("key")!=invite.get("key") or current.get("status")!="PENDING" or day>=expires or int(invite.get("expires",0))!=expires:
		return _mix_fail(info,"INVITATION EXPIRED","Приглашение уже закрыто или срок ответа истёк.")
	var members: Array=current.get("members",[]) if current.get("members") is Array else []
	if members.size()>Rules.PARTY_LIMIT:
		return _mix_fail(info,"PARTY FULL","Лимит пати FACEIT: %d игрока вместе с тобой."%Rules.MAX_PARTY_SIZE)
	if members.size()!=2 or members[0]==members[1] or members[0]!=current.get("sponsor") or members!=invite.get("members") or current.get("member_uids")!=invite.get("member_uids"):
		return _mix_fail(info,"INVITATION UNAVAILABLE","Состав приглашения не подтверждён.")
	var now:=Dialogue.minute(c)
	var s:=Rules.social(c)
	var ctx:={"day":day,"now":now,"expiry":expires,"live":Rules.live_owners(c),"locked":Queue.LFG.locked(c),"reserved":Queue.reserved(c),"public":{}}
	var rows: Array=[]
	info["rows"]=rows
	var reasons:=PackedStringArray()
	var low:=int(c.get("elo",650))
	var high:=low
	for i in range(2):
		var p:=mix_member(c,current,i)
		if p.is_empty():
			return _mix_fail(info,"INVITATION UNAVAILABLE","Аккаунт участника №%d из письма больше недоступен."%(i+1))
		var nick:=str(p["name"])
		if not _has_mix_elo(p): return _mix_fail(info,"INVITATION UNAVAILABLE",nick+": рейтинг FACEIT недоступен.")
		var note:=_mix_availability(c,s,p,ctx)
		var elo:=int(p["elo"])
		low=mini(low,elo)
		high=maxi(high,elo)
		rows.append({"name":nick,"elo":elo,"note":note})
		if not note.is_empty(): reasons.append(nick+": "+note.to_lower())
	var ban:=Moderation.ban_until(c,"you")
	if ban>0: return _mix_fail(info,"BANNED","Твой аккаунт заблокирован в FACEIT"+_mix_until((ban-1)*1440,now,expires)+".")
	if Accounts.session_busy(c): return _mix_fail(info,"PLAYER BUSY","Сначала заверши текущий поиск или матч FACEIT.")
	var left:=Queue.cooldown_remaining(c,"you",now)
	if left>0: return _mix_fail(info,"PARTY INVITE COOLDOWN","У тебя пауза поиска"+_mix_until(now+left,now,expires)+".")
	if not reasons.is_empty(): return _mix_fail(info,"PLAYER UNAVAILABLE"," · ".join(reasons)+".")
	if not sponsor_ready(c,s,str(members[0])):
		return _mix_fail(info,"INVITATION UNAVAILABLE","Ваша связь с отправителем больше не отвечает условиям приглашения.")
	if not str(members[1]) in contacts(c,s,str(members[0])):
		return _mix_fail(info,"INVITATION UNAVAILABLE","Напарники больше не могут собрать этот состав вместе.")
	# Validate against the same temporary guest permission as acceptance.
	# Restore the original dictionary before returning, even on rejection.
	var original: Dictionary=s["requeue_until"]
	s["requeue_until"]=original.duplicate()
	for raw in members:
		var id:=str(raw)
		if id not in s["friends"]: s["requeue_until"][id]=maxi(now+180,int(original.get(id,0)))
	var reason:=Rules.queue_party_reason(c,members)
	s["requeue_until"]=original
	match reason:
		"": return ""
		"PARTY ELO GAP TOO LARGE":
			if Parties.rating_compatible(low,high): return _mix_fail(info,reason,"Текущая разница ELO с напарником не позволяет играть вместе.")
			return _mix_fail(info,reason,"Разница в трио: %d ELO. При минимуме %d допустимо до %d."%[high-low,low,Parties.rating_gap(low)])
		"RELATIONSHIP STRAINED","NOT AN ACCEPTED FRIEND":
			return _mix_fail(info,reason,"Сейчас отношения в группе не позволяют собрать эту пати.")
		_: return _mix_fail(info,reason,reason)

static func accept_mix(c: Dictionary,invite: Dictionary) -> Array:
	if not mix_reason(c,invite).is_empty(): return []
	var n:=state(c)
	var current: Dictionary=n["mix"]
	var s:=Rules.social(c)
	var members: Array=current["members"].duplicate()
	var now:=Dialogue.minute(c)
	for raw in members:
		var id:=str(raw)
		if id not in s["friends"]: s["requeue_until"][id]=maxi(now+180,int(s["requeue_until"].get(id,0)))
		Queue.leave(c,id,now)
	current["status"]="ACCEPTED"
	n["mix_joined"]=int(n["mix_joined"])+1
	return members

static func decline_mix(c: Dictionary,invite: Dictionary) -> bool:
	var current: Dictionary = state(c)["mix"]
	if current.get("key","")!=invite.get("key","?") or current.get("status","")!="PENDING" or int(c.get("day",1))>=int(current.get("expires",0)):
		return false
	current["status"] = "DECLINED"
	return true

# Run only on a real career-day transition, not when opening profiles/mail.
# Exactly one stable roll per eligible day and at most one event per window.
static func tick(c: Dictionary,trial_callback: Callable = Callable()) -> void:
	var n := state(c)
	var day := int(c.get("day",1))
	if day<=int(n["last_day"]):
		return
	n["last_day"] = day
	if n["mix"].get("status","")=="PENDING" and day>=int(n["mix"].get("expires",0)):
		n["mix"]["status"] = "EXPIRED"
	if day<int(n["next_day"]) or Accounts.active_id(c)!="main" or not Accounts.signed_in(c) or Moderation.banned(c,"you"):
		return
	var s := Rules.social(c)
	var sponsors: Array = []
	for raw in s["friends"]:
		var id := str(raw)
		if day>=int(n["sponsor_until"].get(id,0)) and sponsor_ready(c,s,id):
			sponsors.append(id)
	if sponsors.is_empty():
		return
	sponsors.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/career-network-v1"%[str(c.get("player_name","")),day]).hash()
	var sponsor := str(sponsors[rng.randi_range(0,sponsors.size()-1)])
	var h := Dialogue.friendship(c,s,sponsor)
	var trust := int(Dialogue.bond(s,sponsor)["trust"])
	var chance := (0.045 if int(h["level"])==3 else 0.09)*(0.65+float(trust)/200.0)
	if rng.randf()>=chance:
		return
	var person := Accounts.owner(c,sponsor)
	var tag := str(person.get("career_life",{}).get("club",""))
	if not tag.is_empty() and day>=int(n["club_until"].get(tag,0)) and trial_callback.is_valid() and rng.randf()<0.25:
		if bool(trial_callback.call(sponsor)):
			n["club_until"][tag] = day+CLUB_COOLDOWN
			_remember(c,sponsor,"trial_referrals",rng)
			return
	var pool := contacts(c,s,sponsor)
	if pool.is_empty():
		return
	var start := rng.randi_range(0,pool.size()-1)
	var prefer_mix := rng.randf()<0.5
	for i in range(pool.size()):
		var target := str(pool[(start+i)%pool.size()])
		if prefer_mix and create_mix(c,s,sponsor,target):
			_remember(c,sponsor,"mix_invites",rng)
			return
		if introduce(c,s,sponsor,target):
			_remember(c,sponsor,"introduced",rng)
			return
		if not prefer_mix and create_mix(c,s,sponsor,target):
			_remember(c,sponsor,"mix_invites",rng)
			return
