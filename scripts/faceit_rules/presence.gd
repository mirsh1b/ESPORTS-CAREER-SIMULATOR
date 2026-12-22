extends "res://scripts/faceit_rules/common.gd"

const Social = preload("res://scripts/faceit_rules/social.gd")

# A paid agreement already contains consent for the agreed account. Do
# not grant friendship or bypass admission, availability or moderation.
static func paid_partner(c: Dictionary,id: String) -> bool:
	var contract: Dictionary=c.get("darknet_service",{}).get("active",{})
	if contract.is_empty() or id.is_empty() or str(contract.get("helper",""))!=Accounts.owner_id(id) or Accounts.active_id(c)!=str(contract.get("slot","")) or id!=str(contract.get("helper_account","")) or int(c.get("day",1))>int(contract.get("deadline",0)) or int(contract.get("ready_day",0))>0: return false
	var service=load("res://scripts/darknet_service.gd")
	return bool(service._partner_valid(c,contract))

static func party_reason(c: Dictionary, id: String, incoming: bool = false, social_view: Dictionary = {}) -> String:
	if bool(Accounts.owner(c,id).get("faceit_no_account",false)):
		return "NO FACEIT ACCOUNT"
	if c.get("npc_generations", {}).get("retired", {}).has(Accounts.owner_id(id)):
		return "RETIRED"
	var reservation := Activity.commitment_for(c,id,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60)))
	if not reservation.is_empty():
		return reservation
	var s := Social.social(c) if social_view.is_empty() else social_view
	var p := contact_profile(c,id)
	# The paid agreement is not a permanent friend or a rating exception.
	var contracted:=paid_partner(c,id)
	var guest: bool = contracted or Dialogue.minute(c) < int(s["requeue_until"].get(id,0)) or (incoming and id in s["invites"] and int(s["requeue_offers"].get(id,-1)) == int(c.get("day",1)))
	if id == "you" or p.is_empty() or _blocked(s,id) or (not id in s["friends"] and not guest):
		return "NOT AN ACCEPTED FRIEND"
	if contracted and (not party_rating_compatible(c,p) or absi(int(c.get("elo",650))-int(p.get("elo",650)))>DarknetDuo.MAX_GAP):
		return "PARTY ELO GAP TOO LARGE"
	if not party_rating_compatible(c,p) and not Social._current_team_mate(c,id) and not mixed_friend_day(c,s,id):
		return "PARTY ELO GAP TOO LARGE"
	var bond := Dialogue.bond(s,id)
	if int(bond["trust"]) <= 20 or int(bond["tension"]) >= 80:
		return "RELATIONSHIP STRAINED"
	return ""

static func presence(c: Dictionary, id: String, party: Array = [], live: Variant = null) -> String:
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60))
	var person := Accounts.owner(c,id)
	if person.is_empty():
		return "OFFLINE"
	if bool(person.get("faceit_no_account",false)): return "OFFLINE"
	if person.has("retired_day") or c.get("npc_generations",{}).get("retired",{}).has(Accounts.owner_id(id)):
		return "RETIRED"
	if Moderation.banned(c,id,day):
		return "BANNED"
	if Injuries.blocked(person,day): return "INJURED"
	var playing = live_owners(c) if live==null else live
	if playing.has(Accounts.owner_id(id)):
		return "IN MATCH"
	var human_status := SharedQueue.human_status(c,id)
	if not human_status.is_empty(): return human_status
	var reservation := Activity.commitment(c,person,day,minute)
	if not reservation.is_empty():
		return "PLAYER BUSY" if reservation!="INJURED" and Accounts.owner_id(id)!=id else reservation
	var status := Activity.public_status_for(c,id,person,day,minute,true)
	# The activity schedule is authoritative; do not hide eligible players with a second random filter.
	if status=="ONLINE":
		if id in party: return "PARTY"
		if SharedQueue.queued(c,id): return SharedQueue.STATUS
	return status

# Account-facing status projection. Keep the actual person schedule and
# admission rules in presence(); hiding the reason must never allow an
# unavailable person to queue. Exact match and queue slots are observable.
# Party-only explanation. Never expose a person's private routine to the public
# profile or change eligibility in the shared ranked queue.
static func _party_offline_window(c: Dictionary,id: String) -> Dictionary:
	var p := Accounts.owner(c,id)
	if p.is_empty(): return {}
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60))
	if Activity.Athlete.is_athlete(p): return {}
	if Activity.personal_day_off(p,day): return {"reason":"DAY OFF"}
	if Activity.LifePhase.event_busy(p,day,minute): return {"reason":"PERSONAL"}
	if Activity._personal_errand(p,day,minute):
		var span := Activity.errand_window(p,day)
		var end := span.y if minute>=span.x and minute<span.y else Activity.errand_window(p,day-1).y-1440
		return {"reason":"ERRAND","end":end}
	for evening in [false,true]:
		var meal := Activity.meal_window(p,day,evening)
		if minute>=meal.x and minute<meal.y: return {"reason":"MEAL","end":meal.y}
	if not Activity.scheduled_at(p,day,minute): return {"reason":"SCHEDULE"}
	return {}

# A short absence keeps the existing party seat, not a match reservation.
# Forecast only an actual known boundary; never invent a return for sleep,
# work, injuries, long errands, or an unknown offline state.
static func party_break(c: Dictionary,id: String,status: String) -> Dictionary:
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60))
	var now := SharedQueue.stamp(day,minute)
	if status not in ["ON BREAK","OFFLINE"] or not party_reason(c,id).is_empty(): return {}
	if status=="ON BREAK":
		var until := int(Activity.ledger(Accounts.owner(c,id)).get("until",0))
		return {"reason":"REST","until":until} if until>now else {}
	if status!="OFFLINE": return {}
	var absence := _party_offline_window(c,id)
	var end := int(absence.get("end",-1))
	if end<=minute or end-minute>30 or end>=1440: return {}
	if not Activity.can_account(c,id,day,end): return {}
	return {"reason":str(absence["reason"]),"until":SharedQueue.stamp(day,end)}

static func party_absence_label(reason: String,ru: bool) -> String:
	match reason:
		"MEAL": return "Ушёл поесть" if ru else "Meal break"
		"ERRAND": return "Ненадолго по делам" if ru else "Personal errand"
		"REST": return "Перерыв после игры" if ru else "Match break"
		"DAY OFF": return "Сегодня отдыхает" if ru else "Day off"
		"PERSONAL": return "Личные дела" if ru else "Personal plans"
		"SCHEDULE": return "Закончил игровую сессию" if ru else "Gaming session ended"
		_: return "Отошёл" if ru else "Away"

static func party_departure_label(c: Dictionary,id: String,status: String,ru: bool) -> String:
	if status=="OFFLINE": return party_absence_label(str(_party_offline_window(c,id).get("reason","")),ru)
	var labels := {
		"SLEEPING":["Пошёл спать","Went to sleep"],
		"AT SCHOOL":["Учёба","School"],
		"AT WORK":["Работа","Work"],
		"TEAM PRACTICE":["Командная тренировка","Team practice"],
		"TRAINING":["Личная тренировка","Training"],
		"STREAMING":["Начал стрим","Started streaming"],
		"RECOVERING":["Нужно восстановиться","Needs recovery"],
		"DEATHMATCH":["Играет Deathmatch","Playing Deathmatch"],
		"AIM DUEL":["Ушёл на AIM","Playing AIM"],
		"INJURED":["Травма","Injury"],
		"BANNED":["Блокировка FACEIT","FACEIT suspension"],
		"RETIRED":["Недоступен","Unavailable"],
		"IN TOURNAMENT":["Турнир","Tournament"],
		"TEAM MATCH DAY":["Командный матч","Team match"],
		"PREPARING FOR TOURNAMENT":["Подготовка к турниру","Tournament preparation"],
		"IN MATCH":["Уже в матче","Already in a match"]
	}
	var row: Array = labels.get(status,["Больше не может продолжать","No longer available"])
	return str(row[0 if ru else 1])

# A caller may share an initially empty context for one synchronous read pass.
# Never retain it across a world step, account transfer or UI interaction.
static func public_presence(c: Dictionary,id: String,status: String,context: Variant=null) -> String:
	if id=="you": return status
	if status=="IN MATCH":
		if context is Dictionary:
			if not context.has("match_slots"):
				var slots: Dictionary={}
				for game in c.get("live_faceit",{}).get("active",[]):
					if not game is Dictionary or bool(game.get("finished",false)): continue
					var lobby: Variant=game.get("lobby")
					if not lobby is Dictionary: continue
					var stamps: Variant=lobby.get("_identity_at_start")
					if not stamps is Dictionary: continue
					for key in stamps:
						var stamp: Variant=stamps[key]
						if not stamp is Dictionary or stamp.get("slot")!=key: continue
						if not slots.has(key): slots[key]=[]
						slots[key].append(stamp.get("account_uid"))
				context["match_slots"]=slots
			var account:=contact_profile(c,id)
			var uid:=str(account.get("account_uid",id)) if id.begins_with("npc_alt_") else str(account.get("faceit_account_uid","faceit_primary_"+id))
			return "IN MATCH" if not account.is_empty() and uid in context["match_slots"].get(id,[]) else "OFFLINE"
		for game in c.get("live_faceit",{}).get("active",[]):
			if not game is Dictionary or bool(game.get("finished",false)): continue
			var lobby: Variant=game.get("lobby")
			if not lobby is Dictionary: continue
			var stamps: Variant=lobby.get("_identity_at_start")
			if not stamps is Dictionary or not stamps.get(id) is Dictionary: continue
			var row: Dictionary=stamps[id]
			var account := contact_profile(c,id)
			var uid := str(account.get("account_uid",id)) if id.begins_with("npc_alt_") else str(account.get("faceit_account_uid","faceit_primary_"+id))
			if not account.is_empty() and row.get("slot")==id and row.get("account_uid")==uid: return "IN MATCH"
		return "OFFLINE"
	if status in ["ONLINE","OFFLINE","BANNED","PARTY"]: return status
	if status==SharedQueue.STATUS: return status if SharedQueue.queued(c,id) else "OFFLINE"
	# Injury, profession, sleep, training and personal schedule are not
	# necessarily public FACEIT information.
	var profile := contact_profile(c,id)
	if not id.begins_with("npc_alt_"):
		var links=load("res://scripts/link_faceit_connections.gd")
		var verification: Variant=null
		if context is Dictionary:
			if not context.has("verification"): context["verification"]=links.visibility_snapshot(c)
			verification=context["verification"]
		if links.person_fields_visible(c,profile,"you",verification): return status
	return "OFFLINE"

static func public_presence_detail(c: Dictionary,id: String,status: String) -> String:
	return presence_detail(c,id,public_presence(c,id,status))

static func presence_detail(c: Dictionary, id: String, status: String) -> String:
	var day := int(c.get("day",1))
	if status=="INJURED":
		var injury := Injuries.episode(Injuries.condition(Accounts.owner(c,id)))
		if not injury.is_empty(): return "%dd" % maxi(0,int(injury["leave_until"])-day)
	if status=="IN TOURNAMENT" or status=="PREPARING FOR TOURNAMENT":
		var person := Accounts.owner(c,id)
		var event_day := day+1 if status=="PREPARING FOR TOURNAMENT" else day
		return Activity.tournament(c,person,event_day)
	if status==SharedQueue.STATUS:
		var minute := int(c.get("calendar",{}).get("minute",Social.queue_hour(c)*60))
		return "%d′" % SharedQueue.waiting(c,id,SharedQueue.stamp(day,minute))
	if status=="ON BREAK":
		var person := Accounts.owner(c,id)
		var until := int(Activity.ledger(person)["until"])
		return "%02d:%02d" % [floori(float(posmod(until,1440))/60.0),posmod(until,60)]
	return ""

static func availability_reason(c: Dictionary, id: String, live: Variant=null) -> String:
	var status := presence(c,id,[],live)
	return "" if status in ["ONLINE",SharedQueue.STATUS] else status

static func can_message_in(c: Dictionary,s: Dictionary,id: String) -> bool:
	return Accounts.signed_in(c) and not bool(Accounts.owner(c,id).get("faceit_no_account",false)) and not contact_profile(c,id).is_empty() and not _blocked(s,id) and Dialogue.can_write(s,id)

static func can_message(c: Dictionary,id: String) -> bool:
	if not Accounts.signed_in(c): return false
	return can_message_in(c,Social.social(c),id)

static func message_suggestions(c: Dictionary,id: String,language: String,party: Array = []) -> Array:
	if not can_message(c,id):
		return []
	return Dialogue.suggestions(c,Social.social(c),id,presence(c,id,party),Respect.score(c,{},-1,true),language)

# The inbox uses the active account's real relationship and current presence.
static func tick_dialogue(c: Dictionary,party: Array = []) -> bool:
	var s := Social.social(c)
	if not Accounts.signed_in(c): return false
	# Resolve the live-room owner set lazily, once per synchronous dialogue tick.
	var snapshot: Dictionary={}
	return Dialogue.tick(c,s,func(id: String) -> String:
		if not snapshot.has("live"): snapshot["live"]=live_owners(c)
		return presence(c,id,party,snapshot["live"]),func(id: String) -> Dictionary:
		if not Dialogue.can_write(s,id) or _blocked(s,id) or contact_profile(c,id).is_empty() or bool(Accounts.owner(c,id).get("faceit_no_account",false)): return {}
		return Social.inbox_context(c,s,id))
