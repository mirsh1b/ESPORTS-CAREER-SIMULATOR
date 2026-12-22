extends "res://scripts/social_dialogue/common.gd"

const ChatModule = preload("res://scripts/social_dialogue/chat.gd")

static func on_match(c: Dictionary, s: Dictionary, id: String, result: Dictionary, reaction: Dictionary, _teammate: Dictionary) -> Dictionary:
	var won := bool(result.get("won", false))
	var rating := float(result.get("player_rating", 1.0))
	var stress := float(reaction.get("stress", 0.0))
	var conflict := bool(reaction.get("role_conflict", false)) and stress > 2.0
	var trust_delta := (3 if won else 0) + (2 if rating >= 1.2 else (-2 if rating < 0.75 else 0))
	var tolerance := int(traits(id)["patience"])
	if conflict:
		trust_delta -= 3 if tolerance >= 65 else 7
	elif int(friendship(c,s,id)["level"])>=3:
		# A poor scoreboard alone does not erase years of friendship.
		trust_delta = maxi(0,trust_delta)
	adjust(s, id, trust_delta, 2 if not conflict else -3, 10 if conflict else -3)
	remember_friendship(c,s,id)
	var link: Dictionary = s.get("friend_links",{}).get(id,{})
	var matches_since_link := maxi(0,int(s.get("shared_matches",{}).get(id,{}).get("played",0))-int(link.get("matches_at_start",0)))
	if matches_since_link == 1:
		record_friendship_event(s,id,"FIRST_MATCH",int(c.get("day",1)),{"count":matches_since_link})
	elif matches_since_link in [5,10,25,50,100]:
		record_friendship_event(s,id,"MATCHES_"+str(matches_since_link),int(c.get("day",1)),{"count":matches_since_link})
	var intent := "CONFLICT" if conflict else ("CARRY" if rating >= 1.25 else ("STRUGGLE" if rating < 0.75 else ("WIN" if won else "LOSS")))
	if id not in s["friends"] and style(id) == "RESERVED" and not conflict:
		return {}
	# Relationship progression above always happens. Only unsolicited text is gated.
	var value := bond(s,id)
	var now := minute(c)
	if now-int(value.get("last_match_message",-10000))<360 or now-int(s.get("last_match_message",-10000))<60: return {}
	var chance := 12+int(traits(id)["sociability"])/5.0
	if conflict or rating>=1.45 or rating<0.6: chance+=30
	if id in s["friends"]: chance+=12
	if posmod((id+str(now)+intent+"/match-chat").hash(),100)>=chance: return {}
	var msg := emit(c,s,id,intent,"MATCH")
	if not msg.is_empty():
		value["last_match_message"]=now
		s["last_match_message"]=now
	return msg

# One-time migration of recent unanswered legacy messages. Never retry
# deliberately ignored new messages or execute a stale party/friend action.
static func _recover_delayed(c: Dictionary,s: Dictionary,context_for: Callable,now: int) -> void:
	if bool(s.get("delayed_dm_v2",false)) or not context_for.is_valid(): return
	s["delayed_dm_v2"]=true
	var contacts := {}
	for item in s["dialogue_feed"]:
		if item.get("source","")!="PLAYER" or item.get("delivery","")!="UNREAD" or bool(item.get("deferred_considered",false)): continue
		var id := str(item.get("id",""))
		if not can_write(s,id) or now-int(item.get("minute",now))>=2880: continue
		contacts[id]=true
		if contacts.size()>=32: break
	for id in contacts:
		var relation := bond(s,str(id))
		var context: Dictionary=context_for.call(str(id))
		if context.is_empty(): continue
		var history := thread_messages(s,str(id))
		# Prefer the most recent unanswered conversation, not old abandoned chats.
		var candidates: Array=[]
		for msg in history:
			if msg.get("source","")!="PLAYER": continue
			if msg.get("delivery","")!="UNREAD" or now-int(msg.get("minute",now))>=2880: break
			if bool(msg.get("deferred_considered",false)) or not _ordinary_message(msg): continue
			# Unstamped legacy text must not be retroactively turned into consent.
			if load("res://scripts/link_faceit_connections.gd").is_faceit_request(str(msg.get("text",""))): continue
			candidates.append(msg)
			if candidates.size()>=3: break
		candidates.reverse()
		for msg in candidates:
			_queue_delayed(s,str(id),msg,relation,context,float(context.get("authority",0.0)),now)

# Deliver at most one original message per existing social tick. The exact
# serial is resolved in both ledgers; no match actions or trust farming.
static func _deliver_delayed(c: Dictionary,s: Dictionary,status_for: Callable,now: int,context_for: Callable=Callable(),read_for: Callable=Callable()) -> bool:
	if not status_for.is_valid(): return false
	var pending: Dictionary=s.get("delayed_dm",{})
	var ids:=pending.keys()
	if ids.is_empty(): return false
	var cursor:=posmod(int(s.get("reply_visit_cursor",0)),ids.size())
	for offset in range(ids.size()):
		var id=ids[(cursor+offset)%ids.size()]
		s["reply_visit_cursor"]=(cursor+offset+1)%ids.size()
		var items := _pending_items(pending[id])
		if not can_write(s,str(id)):
			pending.erase(id)
			continue
		var relation := bond(s,str(id))
		if int(relation.get("tension",0))>=60 or int(relation.get("trust",40))<=20 or now<int(relation.get("silence_until",-1)):
			pending.erase(id)
			continue
		items=items.filter(func(item): return item is Dictionary and now<int(item.get("expires",0)) and (not bool(item.get("friend_at_send",not item.has("context"))) or id in s["friends"]))
		if items.is_empty():
			pending.erase(id)
			continue
		# No history reconstruction or presence lookup for a future job.
		pending[id]=items
		if not items.any(func(item): return now>=int(item.get("due",0))): continue
		var history := thread_messages(s,str(id))
		var attention=load("res://scripts/npc_chat_attention.gd")
		var by_serial: Dictionary={}
		var answered: Dictionary={}
		for row in history:
			if row.get("source")=="PLAYER": by_serial[int(row.get("serial",-1))]=row
			elif row.get("source")=="DIRECT" and row.has("reply_to_serial"): answered[int(row["reply_to_serial"])]=true
		items=items.filter(func(item):
			var serial:=int(item.get("serial",-1))
			var original: Dictionary=by_serial.get(serial,{})
			return not original.is_empty() and not answered.has(serial) and not attention.closing(str(original.get("text",""))) and not attention.withdraw_previous(str(original.get("text",""))))
		if items.is_empty():
			pending.erase(id)
			continue
		pending[id]=items
		# Select the oldest actionable job, not blindly the first queued job.
		# A reply timer on one question must not prevent reading another.
		var entry: Dictionary={}
		for item in items:
			if now<int(item.get("due",0)): continue
			if entry.is_empty() or int(item.get("due",0))<int(entry.get("due",0)): entry=item
		if entry.is_empty(): continue
		var status := str(status_for.call(str(id)))
		if status in ["RETIRED","BANNED"]:
			pending.erase(id)
			continue
		var outgoing: Dictionary=by_serial.get(int(entry.get("serial",-1)),{})
		if outgoing.get("delivery","") not in ["READ","UNREAD"]:
			items.erase(entry)
			if items.is_empty(): pending.erase(id)
			continue
		var context: Dictionary=entry.get("context",{"friend":true})
		if context_for.is_valid():
			var live_context: Dictionary=context_for.call(str(id))
			if live_context.is_empty() or Policy.attention_chance(live_context,relation)<=0.0:
				pending.erase(id)
				continue
			context=live_context
		var personality:=traits(str(id))
		var scope:=str(context.get("sender_account","main"))
		if outgoing.get("delivery")=="UNREAD":
			if not attention.visit(str(id),scope,status,now,personality,relation) or not attention.mature(str(id),scope,int(outgoing.get("minute",now)),now,int(entry["serial"]),status):
				entry["due"]=now+30
				continue
			if not _mark_outgoing_read(s,str(id),int(entry["serial"]),now):
				entry["due"]=now+60
				continue
			entry["due"]=now+int(attention.reply_delay(str(id),scope,int(entry["serial"]),personality))
			if read_for.is_valid(): read_for.call(str(id),int(entry["serial"]),now)
			return true
		# An independently read message may already be awaiting a reply.
		# Do not reply before its first read + personal response interval.
		var read_at: Variant=outgoing.get("read_minute")
		if (read_at is int or read_at is float) and int(read_at)>=int(outgoing.get("minute",0)):
			var earliest:=int(read_at)+int(attention.reply_delay(str(id),scope,int(entry["serial"]),personality))
			if now<earliest:
				entry["due"]=earliest
				continue
		# A later, explicit withdrawal can arrive while a response is queued.
		# Consider it before generating a reply, but only on a real NPC visit.
		var cancelled:=false
		for row in history:
			if row.get("source")!="PLAYER" or int(row.get("serial",0))<=int(entry["serial"]) or row.get("delivery")!="UNREAD": continue
			if not attention.withdraw_previous(str(row.get("text",""))): continue
			var withdrawal_serial:=int(row["serial"])
			if not attention.visit(str(id),scope,status,now,personality,relation) or not attention.mature(str(id),scope,int(row.get("minute",now)),now,withdrawal_serial,status): continue
			if not _mark_outgoing_read(s,str(id),withdrawal_serial,now): continue
			_cancel_previous_if_withdrawn(s,str(id),withdrawal_serial,now)
			if read_for.is_valid(): read_for.call(str(id),withdrawal_serial,now)
			cancelled=true
			break
		if cancelled: return true
		if not (status in attention.FREE or status in ["PARTY","QUEUED FOR FACEIT"]) or not Policy.allow_deferred_reply(str(id),status,now,history,relation,context):
			entry["due"]=now+30
			continue
		var serial := int(s["dialogue_serial"])+1
		var answer := {}
		var link_requests=load("res://scripts/link_faceit_connections.gd")
		var link_request: bool=not s.has("owner_uid") and outgoing.has(link_requests.FACEIT_REQUEST_FIELD) and link_requests.is_faceit_request(str(outgoing.get("text","")))
		var primary_request: bool=s.has("owner_uid") and bool(outgoing.get("primary_profile_request_v1",false)) and link_requests.is_primary_request(str(outgoing.get("text","")))
		if link_request:
			pass # The permission decision happens only after receipt validation.
		elif primary_request:
			answer={"ru":"По поводу FACEIT: сейчас не могу поделиться профилем.","en":"По поводу FACEIT: сейчас не могу поделиться профилем."}
		elif bool(outgoing.get("recall",false)):
			answer=LinkMemory.recall(s,str(id),str(outgoing.get("topic","OTHER")),history,now)
		elif s.has("owner_uid") and context.get("club_scout")==true and ScoutChat.Staff.is_scout(str(id)):
			answer=ScoutChat.reply(c,s,str(id),str(outgoing["text"]),str(outgoing.get("topic","OTHER")),relation,context)
		elif Chat.Situations.followup_intent(str(outgoing.get("text",""))) and outgoing.get("topic","OTHER")=="OTHER":
			answer={"ru":"Уточни, какой мой ответ ты имеешь в виду?","en":"Уточни, какой мой ответ ты имеешь в виду?"}
		else:
			var fallback: Dictionary={}
			var turn:=Moments.Turns.current(s,str(id),history,now,int(entry["serial"]))
			for attempt in range(16):
				var candidate := ChatModule._conversation_candidate(s,str(id),str(outgoing["text"]),str(outgoing.get("context_text",outgoing["text"])),str(outgoing.get("topic","OTHER")),status,"",relation,float(context.get("authority",entry.get("authority",0.0))),id in s["friends"],0,serial+attempt+floori(float(now)/60.0)*17,context,turn)
				if fallback.is_empty() and not candidate.is_empty(): fallback=candidate
				if not candidate.is_empty() and not Policy.recently_replied(history,candidate):
					answer=candidate
					break
			if answer.is_empty() and attention.asks(str(outgoing.get("text",""))): answer=fallback
		# Non-question chatter may still wait for a fresh response.
		if answer.is_empty() and not link_request:
			entry["due"]=now+60
			continue
		var thread: Array=s.get("dm_threads",{}).get(id,[])
		if not _mark_outgoing_read(s,str(id),int(entry["serial"]),now):
			entry["due"]=now+60
			continue
		if link_request:
			answer=link_requests.answer_faceit_request(c,s,str(id),outgoing,relation,context,now)
		items.erase(entry)
		if items.is_empty(): pending.erase(id)
		var incoming := {"id":id,"source":"DIRECT","reply":answer,"topic":str(outgoing.get("topic","OTHER")),"minute":now,"serial":serial,"reply_to_serial":int(entry["serial"]),"discussion_answer":not link_request and not primary_request and not bool(outgoing.get("recall",false))}
		if not link_request and not primary_request and not bool(outgoing.get("recall",false)): LinkMemory.remember(s,str(id),str(outgoing.get("topic","OTHER")),answer,now)
		var communication_pair: Variant=context.get(Communication.STAMP)
		if Communication.valid_pair(communication_pair) and Communication.valid_pair(outgoing.get(Communication.STAMP)) and outgoing[Communication.STAMP]==communication_pair:
			incoming[Communication.STAMP]=communication_pair.duplicate()
			Communication.exchange(c,outgoing,incoming,communication_pair,false)
		thread.push_front(incoming)
		s["dm_threads"][id]=thread.slice(0,60)
		s["dialogue_feed"].push_front(incoming)
		s["dialogue_feed"]=s["dialogue_feed"].slice(0,160)
		s["dialogue_serial"]=serial
		if link_request and link_requests.faceit_request_can_wait(outgoing):
			link_requests.finish_faceit_request(s,str(id),int(entry["serial"]),"ANSWERED",now)
		relation["last_contact"]=now
		# A previously eligible positive conversation earns the existing daily
		# friendship credit only after a real reply, never for a silent read.
		if bool(entry.get("positive_at_send",false)) and id in s["friends"]:
			var link: Dictionary=s.get("friend_links",{}).get(id,{})
			if int(c.get("day",1))>int(link.get("last_positive_day",-1)):
				adjust(s,str(id),1,0,-1)
				remember_friendship(c,s,str(id),true)
		return true
	return false

static func unread(s: Dictionary,id: String) -> int:
	var count := 0
	for msg in thread_messages(s,id):
		if not ChatModule.owner_read(s,id,msg): count+=1
	return count

static func mark_read(s: Dictionary,id: String,_c: Dictionary={}) -> void:
	if id.is_empty(): return
	if not s.get("link_seen") is Dictionary: s["link_seen"]={}
	var history := thread_messages(s,id)
	if not history.is_empty():
		s["link_seen"][id]=maxi(int(s["link_seen"].get(id,0)),int(history[0].get("serial",0)))
		# Legacy watermark is not proof of actual message exposure.

# Accept only integral, finite timestamps/serials from a JSON save.
static func _receipt_int(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0 or float(value)>9007199254740991.0 or floor(float(value))!=float(value): return -1
	return int(value)

# Return validity (including an already read message), not just a mutation.
# Detached thread/feed copies must agree before a receipt or response is made.
static func _mark_outgoing_read(s: Dictionary,id: String,serial: int,now: int) -> bool:
	if serial<1 or now<0: return false
	var copies: Array=[]
	var first: Dictionary={}
	var first_read:=-1
	var previously_read:=false
	for ledger in [s.get("dm_threads",{}).get(id,[]),s.get("dialogue_feed",[])]:
		if not ledger is Array: return false
		for row in ledger:
			if not row is Dictionary or row.get("id")!=id or _receipt_int(row.get("serial"))!=serial: continue
			if row.get("source")!="PLAYER" or row.is_read_only() or row.get("delivery") not in ["READ","UNREAD"]: return false
			var sent:=_receipt_int(row.get("minute"))
			if sent<0 or sent>now: return false
			if first.is_empty(): first=row
			else:
				for field in ["text","topic","reply","context_text","recall","origin_uid","origin_serial","author_link_uid","recipient_link_uid","author_name","recipient_name","faceit_link_request_v1"]:
					if row.get(field)!=first.get(field): return false
				if sent!=_receipt_int(first.get("minute")) or row.get(Communication.STAMP)!=first.get(Communication.STAMP): return false
			if row.get("delivery")=="READ":
				previously_read=true
				if row.has("read_minute"):
					var stamp:=_receipt_int(row["read_minute"])
					if stamp<sent or stamp>now or (first_read>=0 and first_read!=stamp): return false
					first_read=stamp
			copies.append(row)
	if copies.is_empty(): return false
	if not previously_read: first_read=now
	for row in copies:
		row["delivery"]="READ"
		if first_read>=0: row["read_minute"]=first_read
		else: row.erase("read_minute")
	return true

# Cancellation is effective only when the recipient has actually read the
# explicit withdrawal. Remove the nearest earlier outstanding question,
# preserve every stored message, and never cancel a gameplay action.
static func _cancel_previous_if_withdrawn(s: Dictionary,id: String,serial: int,now: int) -> bool:
	var attention=load("res://scripts/npc_chat_attention.gd")
	for row in thread_messages(s,id):
		if row.get("source")=="PLAYER" and int(row.get("serial",-1))==serial and row.get("delivery")=="READ" and attention.withdraw_previous(str(row.get("text",""))):
			# Idempotent across repeated reads or detached JSON indexes.
			if bool(row.get("withdrawal_processed",false)): return false
			ChatModule._cancel_previous_question(s,id,serial,now)
			return true
	return false
