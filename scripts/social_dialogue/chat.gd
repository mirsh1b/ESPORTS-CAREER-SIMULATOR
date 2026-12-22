extends "res://scripts/social_dialogue/common.gd"

static func suggestions(c: Dictionary,s: Dictionary,id: String,status: String,authority: float,_language: String="ru") -> Array:
	if not can_write(s,id): return []
	var history:=thread_messages(s,id)
	var visible:=history.filter(func(row):return owner_read(s,id,row))
	var relation: Dictionary=s.get("bonds",{}).get(id,{})
	var result:=Chat.Situations.suggestions(id,status,relation,id in s["friends"],authority,visible,int(c.get("day",1)),"ru")
	if history.is_empty() or not Moments.Turns.exposed(s,id,history[0]): return result
	var latest: Dictionary=history[0]
	var at:=Moments.Turns._serial(latest.get("minute"))
	var now:=minute(c)
	if at<0 or at>now or now-at>Moments.Turns.TTL: return result
	var options: Array=[]
	match latest.get("intent",""):
		"CHECKIN": options=["GOALS","HELLO","TRAIN"]
		"WIN","CARRY": options=["PRAISE","DEMO","CELEBRATE"]
		"LOSS","STRUGGLE": options=["LOSS","FEEDBACK","DEMO"]
		"CONFLICT": options=["APOLOGY","ROLE","COMMUNICATION"]
		"PRAISE","ADD": options=["FRIEND","GOALS","HELLO"]
		"APOLOGY": options=["COMMUNICATION","SCHEDULE","REST"]
		"TACTICS": options=["ROLE","COMMUNICATION","IGL"]
		"BUSY": options=["REST","SCHEDULE","WORK"]
	if options.is_empty(): return result
	var helpful: Array=[]
	for topic in options:
		var texts: Array=Chat.Situations.TOPICS[topic].ru
		helpful.append({"topic":topic,"text":texts[posmod(int(latest.get("serial",0))+helpful.size(),texts.size())]})
	return helpful

# Chat actions must not execute while the NPC is unable to respond, or
# when the player is flooding the conversation.
static func can_chat_action(c: Dictionary,s: Dictionary,id: String,status: String,context: Dictionary = {}) -> bool:
	var now := minute(c)
	var relation := bond(s,id)
	return status in ["ONLINE","PARTY","QUEUED FOR FACEIT"] and Policy.recent_count(thread_messages(s,id),now)<3 and Policy.allow_reply(id,status,now,thread_messages(s,id),relation,context)

# Account facts are supplied only by the caller's authorized current view.
# An unknown value is not a fabricated rating, and no new consent is granted.
static func _account_fact(raw: String,context: Dictionary) -> Dictionary:
	var fact := Chat.Situations.fact_intent(raw)
	if fact.is_empty(): return {}
	var visible: Variant=context.get("dialogue_account_facts",{})
	var value: String="Не хочу обсуждать статистику аккаунта здесь. Можешь посмотреть доступный профиль."
	if visible is Dictionary and visible.has(fact):
		var number: int=int(visible[fact])
		value="Сейчас у меня %d Elo."%number if fact=="ELO" else "На этом аккаунте сыграно %d матчей."%number
	return {"ru":value,"en":value}

static func _conversation_candidate(state: Dictionary,id: String,raw: String,context_text: String,topic: String,status: String,detail: String,relation: Dictionary,authority: float,friend: bool,count: int,seed: int,context: Dictionary,turn: String) -> Dictionary:
	if count<3:
		var fact := _account_fact(raw,context)
		if not fact.is_empty(): return fact
		if Chat.Situations.followup_intent(raw):
			var elaboration := Chat.Situations.elaborate(topic,seed)
			if not elaboration.is_empty(): return elaboration
		elif not topic in ["INSULT","APOLOGY","PRAISE","FRIEND"]:
			var personal:=Moments.response(state,id,raw,status,style(id),seed,turn)
			if not personal.is_empty(): return personal
	return Chat.reply(id,context_text,status,detail,relation,authority,friend,count,seed)

static func send_text(c: Dictionary,s: Dictionary,id: String,raw: String,status: String,detail: String,authority: float,action: Dictionary = {},context: Dictionary = {}) -> bool:
	var value := raw.strip_edges().left(300)
	if value.is_empty() or not can_write(s,id):
		return false
	var now := minute(c)
	var relation := bond(s,id)
	var history := thread_messages(s,id)
	var count := Policy.recent_count(history,now)
	var serial := int(s["dialogue_serial"])+1
	var allowed := Policy.allow_reply(id,status,now,history,relation,context)
	var friend: bool = id in s["friends"]
	var removed := false
	if allowed or friend:
		removed = Policy.penalize_spam(relation,count,int(traits(id)["patience"]),friend,allowed or status in ["ONLINE","PARTY","QUEUED FOR FACEIT"],int(context.get("friend_level",1)))
	var answer := {}
	var link_requests=load("res://scripts/link_faceit_connections.gd")
	var link_request: bool=not s.has("owner_uid") and action.is_empty() and link_requests.is_faceit_request(value)
	var staff: bool=s.has("owner_uid") and context.get("club_scout")==true and ScoutChat.Staff.is_scout(id)
	var primary_request: bool=s.has("owner_uid") and not staff and action.is_empty() and link_requests.is_primary_request(value)
	var topic := "OTHER" if link_request or primary_request else Chat.topic(value)
	var recall := not link_request and not primary_request and action.is_empty() and LinkMemory.wants_recall(value)
	var attention=load("res://scripts/npc_chat_attention.gd")
	var closing: bool=action.is_empty() and not recall and (attention.closing(value) or attention.withdraw_previous(value))
	# Only ordinary conversation is paced. Immediate competitive action,
	# spam moderation, apologies and praise keep their established rules.
	# Cold contacts have no delayed-inbox context. Reply immediately rather than
	# marking their first ordinary message unread with nowhere to deliver it.
	var paced: bool=action.is_empty() and not closing and (friend or not context.is_empty()) and topic not in ["INSULT","APOLOGY","PRAISE","PLAY","FRIEND"] and _ordinary_message({"text":value,"topic":topic}) and not attention.active_conversation(history.filter(func(row): return owner_read(s,id,row)),now)
	var deferred: bool=allowed and paced and not removed and count<3
	var context_text := value
	# Explicit follow-up questions inherit the last actual discussion topic,
	# not an invented memory. Action requests are never inferred from context.
	var followup: bool=not recall and not link_request and not primary_request and action.is_empty() and Chat.Situations.followup_intent(value)
	if followup or (recall and topic=="OTHER"):
		var exposed:=history.filter(func(row): return owner_read(s,id,row))
		var previous := DialogueContext.last_answered(exposed,id,now)
		if not previous.is_empty():
			topic=str(previous["topic"])
			if followup: context_text=str(previous["context_text"])
	if removed:
		Policy.end_friendship(s,id,now,relation)
		answer = {"ru":"Хватит. Я удаляю тебя из друзей, не пиши пока."}
		if style(id)=="IMPULSIVE":
			answer = {"ru":"всё, заебал. удаляю, не пиши пока"}
	elif allowed and not deferred and not closing and recall and count<3:
		answer=LinkMemory.recall(s,id,topic,history,now)
	elif allowed and not deferred and not closing and not link_request:
		if primary_request and count<3:
			# LINK resolves the real permission after mirroring the read receipt.
			answer={"ru":"По поводу FACEIT: сейчас не могу поделиться профилем.","en":"По поводу FACEIT: сейчас не могу поделиться профилем."}
		elif staff and count<3:
			answer=ScoutChat.reply(c,s,id,value,topic,relation,context)
		elif staff:
			answer={"ru":"Давай по одному вопросу. Сейчас слишком много сообщений."}
		elif followup and topic=="OTHER" and count<3:
			answer={"ru":"Уточни, какой мой ответ ты имеешь в виду?","en":"Уточни, какой мой ответ ты имеешь в виду?"}
		else:
			var fallback: Dictionary={}
			var turn:=Moments.Turns.current(s,id,history,now)
			for attempt in range(16):
				var candidate := _conversation_candidate(s,id,value,context_text,topic,status,detail,relation,authority,friend,count,serial+attempt,context,turn)
				if not action.is_empty():
					candidate = Chat.party_reply_text(id,str(action["result"]),status,detail,serial+attempt) if action["type"]=="PARTY" else Chat.friend_reply_text(id,str(action["result"]),serial+attempt)
				if fallback.is_empty() and not candidate.is_empty(): fallback=candidate
				if not candidate.is_empty() and (not Policy.recently_replied(history,candidate) or not action.is_empty()):
					answer = candidate
					break
			# Prefer a truthful repeated answer over silently losing a question.
			if answer.is_empty() and count<3 and (attention.asks(value) or followup): answer=fallback
	var feed: Array = s["dialogue_feed"]
	var outgoing := {"id":id,"source":"PLAYER","text":value,"topic":topic,"minute":now,"serial":serial,"delivery":"READ" if (allowed and not deferred) or removed else "UNREAD","deferred_considered":true}
	if outgoing["delivery"]=="READ": outgoing["read_minute"]=now
	var communication_pair: Variant=context.get(Communication.STAMP)
	if Communication.valid_pair(communication_pair): outgoing[Communication.STAMP]=communication_pair.duplicate()
	if link_request and not removed:
		link_requests.capture_faceit_request(c,s,id,outgoing,relation)
		if allowed and not deferred and not closing and count<3:
			answer=link_requests.answer_faceit_request(c,s,id,outgoing,relation,context,now)
	if context_text!=value: outgoing["context_text"]=context_text
	if recall: outgoing["recall"]=true
	if primary_request and not removed and count<3: outgoing["primary_profile_request_v1"]=true
	var threads: Dictionary = s.get("dm_threads",{})
	var thread: Array = threads.get(id,[])
	thread.push_front(outgoing)
	feed.push_front(outgoing)
	s["dialogue_serial"] = serial
	if not answer.is_empty():
		var incoming := {"id":id,"source":"DIRECT","reply":answer,"topic":topic,"minute":now,"serial":serial+1,"reply_to_serial":serial,"discussion_answer":not removed and not recall and not link_request and not primary_request and action.is_empty() and count<3}
		if not action.is_empty() and not removed:
			incoming["action"] = action.duplicate(true)
		elif not removed and not recall and not link_request and not primary_request and count<3: LinkMemory.remember(s,id,topic,answer,now)
		if Communication.valid_pair(communication_pair):
			incoming[Communication.STAMP]=communication_pair.duplicate()
			Communication.exchange(c,outgoing,incoming,communication_pair,false)
		thread.push_front(incoming)
		feed.push_front(incoming)
		s["dialogue_serial"] = serial+1
		if link_request and link_requests.faceit_request_can_wait(outgoing):
			link_requests.finish_faceit_request(s,id,serial,"ANSWERED",now)
	threads[id] = thread.slice(0,60)
	s["dm_threads"] = threads
	# A busy recipient can defer a conversation without losing earlier questions.
	# Admission is decided once using the same public inbox attention model.
	if removed:
		if s.get("delayed_dm") is Dictionary: s["delayed_dm"].erase(id)
	elif outgoing["delivery"]=="READ" and attention.withdraw_previous(value):
		_cancel_previous_question(s,id,serial,now)
	elif not closing and count<3 and action.is_empty() and (not link_request or link_requests.faceit_request_can_wait(outgoing)) and (deferred or (not allowed and status not in ["ONLINE","PARTY","QUEUED FOR FACEIT","RETIRED","BANNED"])):
		var positive:=deferred and friend and not recall and topic not in ["INSULT","APOLOGY","PLAY","OTHER","FRIEND"]
		_queue_delayed(s,id,outgoing,relation,context,authority,now,deferred,positive)
	relation["last_contact"] = now
	relation["messages"] = int(relation["messages"])+1
	# No trust farming from repeated messages, or while the NPC is ignoring chat.
	if count<3 and allowed and not removed and now-int(relation.get("last_action",-10000))>=60:
		if topic=="INSULT":
			adjust(s,id,-3,0,6)
		elif topic=="APOLOGY":
			adjust(s,id,2,0,-6)
		elif topic=="PRAISE" and friend:
			adjust(s,id,1,0,-1)
		relation["last_action"] = now
	# Reward one reciprocal conversation per day, not the number of messages.
	# Insults, apologies, requests and ignored messages do not build history.
	if friend and not removed and not recall and count<3 and not answer.is_empty() and action.is_empty() and not topic in ["INSULT","APOLOGY","PLAY","OTHER","FRIEND"]:
		var link: Dictionary = s.get("friend_links",{}).get(id,{})
		if int(c.get("day",1))>int(link.get("last_positive_day",-1)):
			adjust(s,id,1,0,-1)
		remember_friendship(c,s,id,true)
	while feed.size()>160:
		feed.pop_back()
	return true

static func can_contact(c: Dictionary, s: Dictionary, id: String) -> bool:
	return id in s["friends"] and not id in s["blocked"] and not id in s["muted"] and minute(c) - int(bond(s, id)["last_action"]) >= 60

static func contact(c: Dictionary, s: Dictionary, id: String, action: String) -> bool:
	if not action in ACTIONS or not can_contact(c, s, id):
		return false
	var value := bond(s, id)
	value["last_action"] = minute(c)
	match action:
		"PRAISE":
			adjust(s, id, 2, 0, -1)
		"APOLOGY":
			if int(value["tension"]) > 0:
				adjust(s, id, 4, 0, -12)
				value["apologies"] = int(value["apologies"]) + 1
		"TACTICS":
			adjust(s, id, 1, 2, -2)
		"CHECKIN":
			adjust(s, id, 1, 0, 0)
	emit(c, s, id, action, "DIRECT")
	return true

# Legacy watermark remains a lower bound. New UI receipts are exact per
# message, so scrolling/searching a later message cannot read earlier ones.
static func owner_read(s: Dictionary,id: String,msg: Dictionary) -> bool:
	return msg.get("source","")=="PLAYER" or bool(msg.get("owner_seen",false)) or int(msg.get("serial",0))<=int(s.get("link_seen",{}).get(id,0))

static func _cancel_previous_question(s: Dictionary,id: String,serial: int,now: int) -> void:
	for ledger in [s.get("dm_threads",{}).get(id,[]),s.get("dialogue_feed",[])]:
		for row in ledger:
			if row is Dictionary and row.get("id")==id and row.get("source")=="PLAYER" and int(row.get("serial",-1))==serial:
				row["withdrawal_processed"]=true
	var pending: Dictionary=s.get("delayed_dm",{})
	var items:=_pending_items(pending.get(id,[]))
	var attention=load("res://scripts/npc_chat_attention.gd")
	var previous_serial:=-1
	var link_requests=load("res://scripts/link_faceit_connections.gd")
	var previous_is_link:=false
	var history:=thread_messages(s,id)
	# "Previous question" refers to the actual latest question, even if it
	# has already been answered. Never fall back to an older pending topic.
	for row in history:
		var candidate:=int(row.get("serial",-1))
		if candidate<1 or candidate>=serial or row.get("source")!="PLAYER": continue
		var explicit_link: bool=not s.has("owner_uid") and row.has(link_requests.FACEIT_REQUEST_FIELD) and link_requests.is_faceit_request(str(row.get("text","")))
		if not _ordinary_message(row) or (not explicit_link and not attention.asks(str(row.get("text","")))): continue
		previous_serial=candidate
		previous_is_link=explicit_link and link_requests.faceit_request_can_wait(row)
		break
	if previous_serial<1: return
	if previous_is_link:
		var answered:=false
		for row in history:
			if row.get("source")=="DIRECT" and int(row.get("reply_to_serial",-2))==previous_serial:
				answered=true
				break
		if not answered: link_requests.finish_faceit_request(s,id,previous_serial,"WITHDRAWN",now)
	var target: Dictionary={}
	for item in items:
		if not item is Dictionary or now>=int(item.get("expires",0)): continue
		if int(item.get("serial",-1))==previous_serial:
			target=item
			break
	if target.is_empty(): return
	items.erase(target)
	if items.is_empty(): pending.erase(id)
	else: pending[id]=items
