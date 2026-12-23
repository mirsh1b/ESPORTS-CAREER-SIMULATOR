extends "res://scripts/social_dialogue/common.gd"

const ChatModule = preload("res://scripts/social_dialogue/chat.gd")
const Matches = preload("res://scripts/social_dialogue/matches.gd")

static func tick(c: Dictionary, s: Dictionary, status_for: Callable = Callable(), context_for: Callable = Callable(),read_for: Callable=Callable()) -> bool:
	var now := minute(c)
	if now - int(s["last_social_tick"]) < 60:
		return false
	s["last_social_tick"] = now
	Matches._recover_delayed(c,s,context_for,now)
	if Matches._deliver_delayed(c,s,status_for,now,context_for,read_for): return true
	# LINK has a real second inbox; its recipient-side visits are processed
	# there. Account-local FACEIT uses this projection of the NPC inbox.
	var read_changed:=false
	if not s.has("owner_uid"): read_changed=_passive_account_read(s,status_for,context_for,now)
	if now - int(s["last_unsolicited"]) < 1440:
		return read_changed
	# At most one spontaneous check-in per game day, only from an existing friend.
	for id in s["friends"]:
		if id in s["blocked"] or id in s["muted"]:
			continue
		if not status_for.is_valid() or str(status_for.call(str(id))) not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
			continue
		var value := bond(s, str(id))
		if now<int(value.get("silence_until",-1)) or now - int(value["last_contact"]) < 2880 or posmod(("%s:%d" % [id, floori(float(now) / 60.0)]).hash(),100) >= 1+int(traits(str(id))["sociability"])/25.0:
			continue
		s["last_unsolicited"] = now
		emit(c, s, str(id), "CHECKIN", "FRIEND")
		return true
	return read_changed

static func party_reply(c: Dictionary, s: Dictionary, id: String, online: bool, busy: bool) -> bool:
	var value := bond(s, id)
	if minute(c) - int(value["last_action"]) < 15:
		return false
	value["last_action"] = minute(c)
	var accepted := online and not busy and int(value["trust"]) > 20 and int(value["tension"]) < 80
	emit(c, s, id, "ACCEPT" if accepted else "BUSY", "PARTY")
	return accepted

static func cohesion(s: Dictionary, ids: Array) -> float:
	var bonus := 0.0
	for id in ids:
		var value := bond(s, str(id))
		bonus += (float(value["chemistry"]) / 100.0 * 0.035) - (float(value["tension"]) / 100.0 * 0.05)
	return clampf(bonus, -0.15, 0.14)

# Old saves contain the rendered English text, not its variant id. Recover
# the exact variant when possible rather than replacing a player's nickname.
static func localize_legacy(value: String, _language: String="ru") -> String:
	var language := "ru"
	var separator := value.find(": ")
	if separator < 0:
		return value
	var body := value.substr(separator+2)
	for opening in range(8):
		var prefix := str(OPEN[0][opening])+" "
		if not body.begins_with(prefix):
			continue
		for ending in range(8):
			var suffix := " "+str(CLOSE[0][ending])
			if not body.ends_with(suffix):
				continue
			var middle := body.substr(prefix.length(),body.length()-prefix.length()-suffix.length())
			for intent in INTENTS:
				var index: int = LINES[intent][0].find(middle)
				if index >= 0:
					return value.substr(0,separator+2)+render(intent,opening+8*index+64*ending,language)
	return value

static func mark_visible(s: Dictionary,id: String,serials: Array,now: int,c: Dictionary={},confirmed_out: Variant=null) -> bool:
	if id.is_empty() or serials.is_empty() or now<0: return false
	if id in s.get("blocked",[]) or id in s.get("muted",[]): return false
	var changed:=false
	var confirmed: Array=[]
	var observed: Array=[]
	for ledger in [s.get("dm_threads",{}).get(id,[]),s.get("dialogue_feed",[])]:
		if not ledger is Array: return false
		for row in ledger:
			if row is Dictionary and row.get("id")==id: observed.append(row)
	for raw_serial in serials:
		var serial:=Matches._receipt_int(raw_serial)
		if serial<1 or serial in confirmed: continue
		var copies: Array=[]
		var original: Dictionary={}
		var first_seen:=-1
		var previously_seen:=false
		var valid:=true
		for row in observed:
			if Matches._receipt_int(row.get("serial"))!=serial: continue
			var sent:=Matches._receipt_int(row.get("minute"))
			if row.is_read_only() or row.get("source")=="PLAYER" or sent<0 or sent>now:
				valid=false
				break
			if original.is_empty(): original=row
			else:
				for field in ["source","text","reply","voice","topic","intent","variant","reply_to_serial","action","origin_uid","origin_serial","author_link_uid","recipient_link_uid","author_name","recipient_name"]:
					if row.get(field)!=original.get(field): valid=false
				if sent!=Matches._receipt_int(original.get("minute")) or row.get(Communication.STAMP)!=original.get(Communication.STAMP): valid=false
			if ChatModule.owner_read(s,id,row):
				previously_seen=true
				if row.has("owner_read_minute"):
					var stamp:=Matches._receipt_int(row["owner_read_minute"])
					if stamp<sent or stamp>now or (first_seen>=0 and first_seen!=stamp): valid=false
					else: first_seen=stamp
			copies.append(row)
		if not valid or copies.is_empty(): continue
		if not previously_seen: first_seen=now
		for row in copies:
			if not ChatModule.owner_read(s,id,row):
				row["owner_seen"]=true
				changed=true
			if first_seen>=0 and Matches._receipt_int(row.get("owner_read_minute"))!=first_seen:
				row["owner_read_minute"]=first_seen
				changed=true
		confirmed.append(serial)
		# Report only serials that passed all copy and chronology checks.
		if confirmed_out is Array: confirmed_out.append(serial)
	if changed and not c.is_empty() and not confirmed.is_empty(): Communication.read_thread(c,observed,confirmed,now)
	return changed

static func total_unread(s: Dictionary) -> int:
	var ids: Dictionary={}
	for id in s.get("dm_threads",{}): ids[str(id)]=true
	for row in s.get("dialogue_feed",[]):
		if row is Dictionary: ids[str(row.get("id",""))]=true
	var count:=0
	for id in ids:
		if id.is_empty() or id in s.get("blocked",[]) or id in s.get("muted",[]): continue
		count+=Matches.unread(s,id)
	return count

# Silent account-local NPC visits. Only retained outgoing messages, and no
# new competitive actions, replies, name evidence or changes in relationship.
static func _passive_account_read(s: Dictionary,status_for: Callable,context_for: Callable,now: int) -> bool:
	if not status_for.is_valid() or not context_for.is_valid(): return false
	var threads: Dictionary=s.get("dm_threads",{})
	var ids:=threads.keys()
	if ids.is_empty(): return false
	var cursor:=posmod(int(s.get("read_visit_cursor",0)),ids.size())
	var attention=load("res://scripts/npc_chat_attention.gd")
	var changed:=false
	for offset in range(mini(3,ids.size())):
		var id:=str(ids[(cursor+offset)%ids.size()])
		s["read_visit_cursor"]=(cursor+offset+1)%ids.size()
		if not can_write(s,id): continue
		var history:=thread_messages(s,id)
		if not history.any(func(row): return row.get("source")=="PLAYER" and row.get("delivery")=="UNREAD" and _ordinary_message(row) and now-int(row.get("minute",now))<=4320): continue
		var context: Dictionary=context_for.call(id)
		if context.is_empty(): continue
		var relation: Dictionary=s.get("bonds",{}).get(id,{})
		var status:=str(status_for.call(id))
		var personality:=traits(id)
		if not attention.visit(id,str(context.get("sender_account","main")),status,now,personality,relation): continue
		var serials: Array=[]
		for row in history:
			if row.get("source")!="PLAYER" or row.get("delivery")!="UNREAD" or not _ordinary_message(row): continue
			var sent:=int(row.get("minute",now))
			var serial:=int(row.get("serial",-1))
			if serial<1 or not Policy.has_attention(id,sent,relation,context) or not attention.mature(id,"faceit",sent,now,serial,status): continue
			serials.append(serial)
			if serials.size()>=int(attention.budget(status,personality)): break
		if serials.is_empty(): continue
		serials.sort()
		for serial in serials:
			if not Matches._mark_outgoing_read(s,id,int(serial),now): continue
			changed=true
			Matches._cancel_previous_if_withdrawn(s,id,int(serial),now)
	return changed

static func suggestions(c: Dictionary,s: Dictionary,id: String,status: String,authority: float,_language: String="ru") -> Array:
	return ChatModule.suggestions(c, s, id, status, authority, _language)

static func can_chat_action(c: Dictionary,s: Dictionary,id: String,status: String,context: Dictionary = {}) -> bool:
	return ChatModule.can_chat_action(c, s, id, status, context)

static func send_text(c: Dictionary,s: Dictionary,id: String,raw: String,status: String,detail: String,authority: float,action: Dictionary = {},context: Dictionary = {}) -> bool:
	return ChatModule.send_text(c, s, id, raw, status, detail, authority, action, context)

static func can_contact(c: Dictionary, s: Dictionary, id: String) -> bool:
	return ChatModule.can_contact(c, s, id)

static func contact(c: Dictionary, s: Dictionary, id: String, action: String) -> bool:
	return ChatModule.contact(c, s, id, action)

static func owner_read(s: Dictionary,id: String,msg: Dictionary) -> bool:
	return ChatModule.owner_read(s, id, msg)

static func on_match(c: Dictionary, s: Dictionary, id: String, result: Dictionary, reaction: Dictionary, _teammate: Dictionary) -> Dictionary:
	return Matches.on_match(c, s, id, result, reaction, _teammate)

static func _recover_delayed(c: Dictionary,s: Dictionary,context_for: Callable,now: int) -> void:
	Matches._recover_delayed(c, s, context_for, now)

static func _deliver_delayed(c: Dictionary,s: Dictionary,status_for: Callable,now: int,context_for: Callable=Callable(),read_for: Callable=Callable()) -> bool:
	return Matches._deliver_delayed(c, s, status_for, now, context_for, read_for)

static func unread(s: Dictionary,id: String) -> int:
	return Matches.unread(s, id)

static func mark_read(s: Dictionary,id: String,_c: Dictionary={}) -> void:
	Matches.mark_read(s, id, _c)

static func _receipt_int(value: Variant) -> int:
	return Matches._receipt_int(value)

static func _mark_outgoing_read(s: Dictionary,id: String,serial: int,now: int) -> bool:
	return Matches._mark_outgoing_read(s, id, serial, now)

static func _cancel_previous_if_withdrawn(s: Dictionary,id: String,serial: int,now: int) -> bool:
	return Matches._cancel_previous_if_withdrawn(s, id, serial, now)
