extends RefCounted

# LINK storage belongs to a physical person, never a FACEIT inventory slot.
# Old account-bound ledgers are deliberately left in their original accounts.
const Identity = preload("res://scripts/identity_link.gd")
const Channels = preload("res://scripts/link_channel_store.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const SocialEvents = preload("res://scripts/identity_social_events.gd")
const DisclosureMemory = preload("res://scripts/identity_disclosure_memory.gd")
const LinkConsent = preload("res://scripts/link_faceit_connections.gd")
const RankedContacts = preload("res://scripts/faceit_npc_contacts.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Lookup = preload("res://scripts/roster_lookup.gd")
const Respect = preload("res://scripts/player_respect.gd")
const ScoutStaff = preload("res://scripts/club_scout_staff.gd")
const ScoutChat = preload("res://scripts/club_scout_chat.gd")
const KEY := "link_private_inbox"
const VERSION := 1
const INTRO_KEY := "link_ranked_intro_v1"
const INTRO_LIMIT := 32
const CONTACT_LIMIT := 120

static func person(c: Dictionary,id: String,include_retired: bool=false) -> Dictionary:
	if Identity.uid_for(id).is_empty() or id=="you": return {}
	if ScoutStaff.is_scout(id): return ScoutStaff.person(id)
	var p := Lookup.active(c.get("faceit_players",[]),id)
	if p.is_empty() and include_retired:
		var retired: Variant=c.get("npc_generations",{}).get("retired",{}).get(id,{})
		if retired is Dictionary: p=retired
	return p

static func author(c: Dictionary,id: String,include_retired: bool=false) -> Dictionary:
	if id=="you": return Identity.player_author(Channels.state(c))
	var p := person(c,id,include_retired)
	if not include_retired: return Identity.npc_author(id,p)
	var identity := Identity.npc_identity(p,id)
	if identity.is_empty(): return {}
	return {"id":id,"link_uid":identity["link_uid"],"name":identity["nickname"]}

static func state(c: Dictionary,owner: String="you") -> Dictionary:
	var own := author(c,owner)
	if own.is_empty(): return {}
	if not c.has(KEY): c[KEY]={"version":VERSION,"people":{}}
	var root: Variant=c[KEY]
	if not root is Dictionary or root.get("version")!=VERSION or not root.get("people") is Dictionary: return {}
	var uid: String=own["link_uid"]
	var people: Dictionary=root["people"]
	if not people.has(uid): people[uid]={"owner_uid":uid}
	var value: Variant=people[uid]
	if not value is Dictionary or value.get("owner_uid")!=uid: return {}
	# Reuse the dialogue engine's bounded history, memory and cooldown schema.
	# Saved contacts are an address book, not a FACEIT friendship or party grant.
	var defaults := {"contacts":[],"friends":[],"blocked":[],"muted":[],"bonds":{},"friend_links":{},"shared_matches":{},"invites":[],"invite_expiry":{},"requeue_offers":{},"requeue_until":{},"party_cooldown":{},"friend_requests":{},"friend_cooldown":{},"dialogue_feed":[],"dm_threads":{},"dialogue_serial":0,"last_social_tick":-10000,"last_unsolicited":-10000,"link_seen":{},"link_topic_memory":{},"delayed_dm":{},"delayed_dm_v2":true}
	for key in defaults:
		if not value.has(key): value[key]=defaults[key]
		elif defaults[key] is int:
			if not (value[key] is int or value[key] is float): return {}
		elif typeof(value[key])!=typeof(defaults[key]): return {}
	return value

# Non-creating access for read receipts and existing group relationships.
static func existing_state(c: Dictionary,owner: String="you") -> Dictionary:
	var identity := author(c,owner,true)
	if identity.is_empty(): return {}
	var root: Variant=c.get(KEY,{})
	if not root is Dictionary or root.get("version")!=VERSION or not root.get("people") is Dictionary: return {}
	var s: Variant=root["people"].get(identity["link_uid"],{})
	if not s is Dictionary or s.get("owner_uid")!=identity["link_uid"]: return {}
	for field in ["dm_threads","link_seen","delayed_dm","bonds"]:
		if not s.get(field) is Dictionary: return {}
	if not s.get("dialogue_feed") is Array: return {}
	return s

static func can_message(c: Dictionary,id: String,owner: String="you") -> bool:
	if owner==id or author(c,id).is_empty(): return false
	var s := state(c,owner)
	if s.is_empty() or id in s["blocked"] or id in s["muted"]: return false
	# Recipient restrictions are person-local too. Avoid materializing an
	# inbox merely by opening another person's profile.
	if not c[KEY]["people"].has(Identity.uid_for(id)): return true
	var other := existing_state(c,id)
	return not other.is_empty() and other.get("blocked") is Array and other.get("muted") is Array and not owner in other["blocked"] and not owner in other["muted"]

static func set_contact(c: Dictionary,id: String,enabled: bool,owner: String="you") -> bool:
	if owner==id or Identity.uid_for(id).is_empty(): return false
	var s := state(c,owner)
	if s.is_empty(): return false
	if enabled:
		if author(c,id).is_empty() or id in s["blocked"] or id in s["contacts"]: return false
		s["contacts"].append(id)
	else:
		if not id in s["contacts"]: return false
		s["contacts"].erase(id)
	return true

static func restrict(c: Dictionary,id: String,key: String,enabled: bool,owner: String="you") -> bool:
	if not key in ["blocked","muted"] or owner==id or author(c,id,true).is_empty(): return false
	var s := state(c,owner)
	if s.is_empty(): return false
	var list: Array=s[key]
	if enabled==list.has(id): return false
	if enabled:
		list.append(id)
		s["delayed_dm"].erase(id)
		var other := existing_state(c,id)
		if not other.is_empty(): other["delayed_dm"].erase(owner)
	else: list.erase(id)
	return true

# LINK reflects a person's actual routine. A FACEIT ban, registration,
# sign-in or daily ranked quota is not a social-network logout.
static func presence(c: Dictionary,id: String) -> String:
	if ScoutStaff.is_scout(id): return ScoutStaff.presence(c,id)
	var p := person(c,id,true)
	if p.is_empty(): return "OFFLINE"
	if Identity.npc_author(id,p).is_empty(): return "RETIRED" if p.has("retired_day") or bool(p.get("retired",false)) else "OFFLINE"
	for game in c.get("live_faceit",{}).get("active",[]):
		if not game is Dictionary: continue
		var lobby: Dictionary=game.get("lobby",{})
		var stamp: Variant=lobby.get("_identity_at_start",{})
		if stamp is Dictionary and not stamp.is_empty():
			for row in stamp.values():
				if row is Dictionary and row.get("operator_id")==id: return "IN MATCH"
		elif not lobby.has("_identity_at_start"):
			for row in lobby.get("ours",[])+lobby.get("theirs",[]):
				if row is Dictionary and row.get("id")==id: return "IN MATCH"
	var day := int(c.get("day",1))
	var at := int(c.get("calendar",{}).get("minute",480))
	var status := Activity.public_status(c,id,day,at)
	return "ONLINE" if status in ["FACEIT LIMIT REACHED","WEEKLY FACEIT LIMIT"] else status

# Reuse the existing inbox attention model and its daily deterministic roll.
# Only person-level career achievements contribute; unlinked account ratings
# and alternate-account reputation cannot be used to reroll LINK attention.
static func _personal_respect(c: Dictionary,id: String) -> float:
	var p := {} if id=="you" else person(c,id)
	var parts := Respect.breakdown(c,p,0,false)
	var total := 0.0
	for key in ["professional","trophies","annual","amateur"]: total+=float(parts.get(key,0.0))
	return clampf(total,0.0,100.0)

static func _context(c: Dictionary,s: Dictionary,id: String,owner: String) -> Dictionary:
	var p := person(c,id)
	if p.is_empty() or not can_message(c,id,owner): return {}
	var traits := Dialogue.traits(id)
	# A known LINK contact must not be evaluated as an unfamiliar rookie on
	# every message. Use authenticated, reciprocal personal messages only;
	# no FACEIT rating, shared-match counter or automatic friendship grant.
	var encounters := 0
	if s.get("dm_threads",{}).has(id):
		var other := existing_state(c,id)
		if not other.is_empty():
			var history := SocialEvents.exchange_summary(owner,id,s,other,Dialogue.minute(c))
			if bool(history.get("reciprocal",false)):
				encounters=mini(6,mini(int(history.get("sent_read",0)),int(history.get("received_read",0))))
	if ScoutStaff.is_scout(id):
		var friendly:=int(s.get("bonds",{}).get(id,{}).get("scout_friend_since",0))>0
		return {"club_scout":true,"friend":friendly,"friend_active":friendly,"friend_level":int(friendly),
			"encounters":encounters,"authority":0.0,"target_respect":0.0,"professional":false,
			"patience":traits["patience"],"sociability":traits["sociability"],"sender_account":s["owner_uid"]}
	return {"friend":false,"friend_level":0,"friend_active":false,"target_respect":_personal_respect(c,id),"authority":_personal_respect(c,owner),"sender_elo":650,"target_elo":650,"encounters":encounters,"professional":Activity.category(p) in ["T1","T2","T3"],"patience":traits["patience"],"sociability":traits["sociability"],"sender_account":s["owner_uid"]}

# Serial numbers belong to each owner's inbox. Preserve a stable origin key
# across the two bounded views; never treat two account slots as participants.
static func _append(s: Dictionary,id: String,msg: Dictionary) -> void:
	var thread: Array=s["dm_threads"].get(id,[])
	thread.push_front(msg)
	s["dm_threads"][id]=thread.slice(0,60)
	s["dialogue_feed"].push_front(msg)
	s["dialogue_feed"]=s["dialogue_feed"].slice(0,160)
	s["dialogue_serial"]=msg["serial"]

# Record only the outcome of an actual paired read. The account UID stays
# on the recipient's private row, never on the requester's message.
static func _resolve_profile_request(c: Dictionary,recipient: String,sender: String,incoming: Dictionary,outgoing: Dictionary) -> void:
	if recipient=="you" or not outgoing.get("text") is String or not LinkConsent.is_primary_request(outgoing["text"]): return
	if outgoing.get("delivery")!="READ" or SocialEvents.paired(recipient,sender,incoming,outgoing,Dialogue.minute(c)).is_empty(): return
	if incoming.has("link_request_resolved"): return
	var own := existing_state(c,recipient)
	var peer := existing_state(c,sender)
	if own.is_empty() or peer.is_empty(): return
	var expected: Variant=incoming.get("link_request_uid")
	if not expected is String: return
	# Private delivery metadata also needs to agree across detached saved
	# indexes. A conflicting or previously resolved copy fails closed.
	for ledger in [own["dm_threads"].get(sender,[]),own["dialogue_feed"]]:
		for row in ledger:
			if not row is Dictionary or row.get("serial")!=incoming.get("serial") or row.get("origin_uid")!=incoming.get("origin_uid") or row.get("origin_serial")!=incoming.get("origin_serial"): continue
			if row.is_read_only() or row.get("link_request_uid")!=expected or row.has("link_request_resolved") or not SocialEvents._same_message(row,incoming): return
	var permitted := can_message(c,sender,recipient)
	var profile := person(c,recipient)
	var already_visible: bool = permitted and not expected.is_empty() and LinkConsent.primary_uid(profile)==expected and LinkConsent.npc_visible(c,profile,sender)
	var shared: bool = permitted and not already_visible and LinkConsent.consider_primary_request(c,recipient,sender,outgoing["text"],int(c.get("day",1)),expected)
	# Update the exact local serial in both indexes, also after JSON reload.
	for ledger in [own["dm_threads"].get(sender,[]),own["dialogue_feed"]]:
		for row in ledger:
			if row is Dictionary and row.get("serial")==incoming.get("serial") and row.get("origin_uid")==incoming.get("origin_uid") and row.get("origin_serial")==incoming.get("origin_serial"):
				row["link_request_resolved"]=true
				row.erase("link_request_uid")
	for ledger in [peer["dm_threads"].get(recipient,[]),peer["dialogue_feed"]]:
		for row in ledger:
			if row is Dictionary and row.get("serial")==outgoing.get("serial") and row.get("origin_uid")==outgoing.get("origin_uid") and row.get("origin_serial")==outgoing.get("origin_serial"):
				row["link_request_result"]="SHARED" if shared else ("ALREADY_VISIBLE" if already_visible else "NO_NEW_ACCESS")

static func _mirror(c: Dictionary,owner: String,peer_id: String,msg: Dictionary) -> void:
	var other := state(c,peer_id)
	if other.is_empty(): return
	var entry := msg.duplicate(true)
	var thread: Array=other["dm_threads"].get(owner,[])
	for row in thread:
		if row.get("origin_uid")==msg["origin_uid"] and int(row.get("origin_serial",-1))==int(msg["origin_serial"]): return
	entry["id"]=owner
	entry["serial"]=int(other["dialogue_serial"])+1
	entry["source"]="DIRECT" if msg.get("source","")=="PLAYER" else "PLAYER"
	entry.erase("reply_to_serial")
	if msg.has("reply_to_serial"):
		for row in thread:
			if row.get("origin_uid")==msg["origin_uid"] and int(row.get("origin_serial",-1))==int(msg["reply_to_serial"]):
				entry["reply_to_serial"]=row["serial"]
				break
	entry.erase("owner_seen")
	entry.erase("owner_read_minute")
	entry.erase("read_minute")
	entry.erase("withdrawal_processed")
	if entry["source"]=="PLAYER": entry["delivery"]="UNREAD"
	else: entry.erase("delivery")
	entry["deferred_considered"]=true
	entry.erase("link_request_uid")
	entry.erase("link_request_resolved")
	entry.erase("link_request_result")
	if entry["source"]=="DIRECT" and peer_id!="you" and not ScoutStaff.is_scout(peer_id) and msg.get("text") is String and LinkConsent.is_primary_request(msg["text"]):
		entry["link_request_uid"]=LinkConsent.primary_request_uid(c,peer_id)
	_append(other,owner,entry)
	if msg.get("source","")=="PLAYER" and msg.get("delivery","")=="READ":
		Dialogue.mark_visible(other,owner,[int(entry["serial"])],Dialogue.minute(c))
		SocialEvents.remember_read(c,peer_id,owner,entry,msg,Dialogue.minute(c))
		_resolve_profile_request(c,peer_id,owner,entry,msg)
	elif entry["source"]=="PLAYER" and entry.has("reply_to_serial"):
		Dialogue.mark_visible(other,owner,[int(entry["reply_to_serial"])],Dialogue.minute(c))
		# A delivered delayed reply proves only its original question was read.
		# Do not mark unrelated earlier messages or learn their authors by proxy.
		var own := existing_state(c,owner)
		if not own.is_empty():
			var answered: Array=[]
			for ledger in [thread,other["dialogue_feed"]]:
				for row in ledger:
					if row is Dictionary and row.get("id")==owner and int(row.get("serial",-1))==int(entry["reply_to_serial"]): answered.append(row)
			SocialEvents.mark_receipts(c,peer_id,owner,answered,own["dm_threads"].get(peer_id,[]),own["dialogue_feed"],Dialogue.minute(c),func(incoming: Dictionary,outgoing: Dictionary): _resolve_profile_request(c,peer_id,owner,incoming,outgoing))

static func _stamp_new(c: Dictionary,s: Dictionary,owner: String,before: int) -> void:
	var own := author(c,owner)
	var fresh: Array=[]
	for msg in s["dialogue_feed"]:
		if int(msg.get("serial",0))<=before: break
		fresh.append(msg)
	fresh.reverse()
	for msg in fresh:
		var id := str(msg.get("id",""))
		var peer := author(c,id,true)
		if own.is_empty() or peer.is_empty(): continue
		var outgoing: bool=msg.get("source","")=="PLAYER"
		# The original outgoing has already been mirrored and its exact read
		# receipt resolved. Answer that actual outcome, not a generic PLAY line.
		if not outgoing and msg.has("reply_to_serial"):
			for question in s["dm_threads"].get(id,[]):
				if question.get("source")!="PLAYER" or int(question.get("serial",-1))!=int(msg["reply_to_serial"]) or not bool(question.get("primary_profile_request_v1",false)): continue
				var outcome := str(question.get("link_request_result",""))
				var text := "Пока не готов делиться своим FACEIT. Давай пообщаемся здесь."
				if outcome=="SHARED": text="Держи, открыл тебе доступ к своему FACEIT. Посмотри мой профиль LINK."
				elif outcome=="ALREADY_VISIBLE": text="Мой FACEIT уже доступен в профиле LINK, можешь открыть его оттуда."
				msg["reply"]={"ru":text,"en":text}
				msg["discussion_answer"]=false
				for copy in s["dm_threads"].get(id,[]):
					if int(copy.get("serial",-1))==int(msg["serial"]):
						copy["reply"]=msg["reply"].duplicate()
						copy["discussion_answer"]=false
				break
		var sender: Dictionary=own if outgoing else peer
		var receiver: Dictionary=peer if outgoing else own
		var fields := {"author_link_uid":sender["link_uid"],"author_name":sender["name"],"recipient_link_uid":receiver["link_uid"],"recipient_name":receiver["name"],"origin_uid":own["link_uid"],"origin_serial":msg["serial"]}
		for key in fields: msg[key]=fields[key]
		# JSON round trips may detach the feed index from the thread entries.
		for row in s["dm_threads"].get(id,[]):
			if int(row.get("serial",-1))!=int(msg.get("serial",-2)): continue
			for key in fields: row[key]=fields[key]
			break
		_mirror(c,owner,id,msg)
		# Friendship with staff is a two-sided LINK bond, never a FACEIT
		# invitation, a contact-list write on the player's behalf or a perk.
		if not outgoing and ScoutStaff.is_scout(id) and bool(msg.get("discussion_answer",false)) and msg.get("reply") is Dictionary and msg["reply"].get("scout_friend") is bool:
			var opposite:=existing_state(c,id)
			if not opposite.is_empty() and can_message(c,id,owner):
				var day:=int(c.get("day",1))
				var mine:=Dialogue.bond(s,id)
				var theirs:=Dialogue.bond(opposite,owner)
				if msg["reply"]["scout_friend"]:
					mine["scout_friend_since"]=day
					theirs["scout_friend_since"]=day
				else:
					mine.erase("scout_friend_since")
					theirs.erase("scout_friend_since")

static func send(c: Dictionary,id: String,raw: String,owner: String="you") -> bool:
	var value := raw.strip_edges().left(300)
	if value.is_empty() or not can_message(c,id,owner): return false
	var s := state(c,owner)
	if state(c,id).is_empty(): return false
	var before := int(s["dialogue_serial"])
	if id=="you":
		# NPCs use the same address rules. A real human must answer their
		# own messages; do not generate a response or mutate FACEIT for them.
		_append(s,id,{"id":id,"source":"PLAYER","text":value,"topic":Dialogue.Chat.topic(value),"minute":Dialogue.minute(c),"serial":before+1,"delivery":"UNREAD","deferred_considered":true})
	else:
		var context := _context(c,s,id,owner)
		if context.is_empty(): return false
		var action := {}
		# Account-specific actions remain in FACEIT. A LINK message must never
		# secretly invite an account or establish a competitive friendship.
		if not ScoutStaff.is_scout(id):
			if Dialogue.Chat.Situations.party_intent(value): action={"type":"PARTY","result":"LINK ONLY"}
			elif Dialogue.Chat.Situations.friend_intent(value): action={"type":"FRIEND","result":"LINK ONLY"}
		if not Dialogue.send_text(c,s,id,value,presence(c,id),"",float(context["authority"]),action,context): return false
	_stamp_new(c,s,owner,before)
	if not s["delayed_dm"].is_empty():
		var root: Dictionary=c[KEY]
		if not root.get("pending_owners") is Array: root["pending_owners"]=[]
		if not owner in root["pending_owners"]: root["pending_owners"].append(owner)
	return true

# Explicit whole-thread acknowledgement uses the same validation as the
# visible-message path. A legacy watermark must not bypass read validation.
static func mark_read(c: Dictionary,id: String,owner: String="you") -> void:
	var s := existing_state(c,owner)
	if s.is_empty() or not s["dm_threads"].has(id): return
	var serials: Array=[]
	for row in Dialogue.thread_messages(s,id):
		if row.get("source")!="DIRECT": continue
		var serial:=SocialEvents._integer(row.get("serial"))
		if serial>0 and not serial in serials: serials.append(serial)
	mark_visible(c,id,serials,owner)

# Selective notices are private to the recipient. Reuse LINK presence and
# two-way restrictions without allocating a new inbox just to read a notice.
static func _disclosure_read_status(c: Dictionary,recipient: String,subject: String) -> String:
	if recipient=="you" or recipient==subject or author(c,recipient).is_empty() or author(c,subject).is_empty(): return "CANCEL"
	for pair in [[recipient,subject],[subject,recipient]]:
		var s := existing_state(c,str(pair[0]))
		if s.is_empty(): continue
		var peer: String=pair[1]
		for field in ["blocked","muted"]:
			var restrictions: Variant=s.get(field)
			if not restrictions is Array or peer in restrictions: return "CANCEL"
	var status := presence(c,recipient)
	return "READ" if status in ["ONLINE","PARTY","QUEUED FOR FACEIT"] else "WAIT"

# A suggestion is not a contact or a disclosure. It expires rather than
# identifying a different owner when an account is sold before delivery.
static func _intro_valid(c: Dictionary,id: String,uid: String) -> bool:
	var p := person(c,id)
	return not p.is_empty() and not uid.is_empty() and not id.begins_with("npc_alt_") and LinkConsent.primary_uid(p)==uid and LinkConsent.npc_connected(p) and LinkConsent.eligible(c,id,id,uid)

# A queued introduction is permission to reconsider, not a durable grant.
# A dispute or FACEIT block after the original match cancels it.
static func _intro_pair_valid(c: Dictionary,a: String,b: String,day: int) -> bool:
	var relation := RankedContacts.row(c,person(c,a),person(c,b),day)
	return relation.get("status")=="FRIEND" and int(relation.get("games",0))>=6 and int(relation.get("trust",40))>=65 and int(relation.get("tension",0))<20 and day>=int(relation.get("cooldown",0))

static func queue_ranked_intro(c: Dictionary,a: String,a_uid: String,b: String,b_uid: String,day: int) -> void:
	if day<1 or int(c.get("day",0))!=day or a==b or a=="you" or b=="you" or c.is_read_only(): return
	if bool(c.get("_world_generation_active",false)) or Identity.uid_for(a).is_empty() or Identity.uid_for(b).is_empty(): return
	# Avoid constructing inboxes on matchmaking or merely viewing a profile.
	var sa := existing_state(c,a)
	var sb := existing_state(c,b)
	if b in sa.get("contacts",[]) or a in sb.get("contacts",[]) or sa.get("dm_threads",{}).has(b) or sb.get("dm_threads",{}).has(a): return
	if LinkConsent._link_restricted(c,a,b): return
	var pending: Variant=c.get(INTRO_KEY,{})
	if not pending is Dictionary or pending.is_read_only(): return
	var key := JSON.stringify([a,b] if a<b else [b,a]).sha256_text()
	if pending.has(key) or pending.size()>=INTRO_LIMIT: return
	if not _intro_valid(c,a,a_uid) or not _intro_valid(c,b,b_uid) or not _intro_pair_valid(c,a,b,day): return
	var sender := a if posmod((key+str(day)).hash(),2)==0 else b
	pending[key]={"a":a,"b":b,"a_uid":a_uid,"b_uid":b_uid,"sender":sender,"day":day,"expires":day+3}
	c[INTRO_KEY]=pending

static func _tick_ranked_intro(c: Dictionary) -> bool:
	var pending: Variant=c.get(INTRO_KEY)
	if not pending is Dictionary or pending.is_empty() or bool(c.get("_world_generation_active",false)): return false
	var now := Dialogue.minute(c)
	var day := int(c.get("day",1))
	var hour := floori(float(now)/60.0)
	if hour<=int(c.get("link_ranked_intro_hour",-1)): return false
	c["link_ranked_intro_hour"]=hour
	# At most one successful introduction per hour, two candidates inspected.
	# Waiting and expiration never fabricate a message from either participant.
	var changed := false
	var keys: Array=pending.keys()
	for key in keys:
		var candidate: Variant=pending[key]
		if not candidate is Dictionary or day>=int(candidate.get("expires",0)):
			pending.erase(key)
			changed=true
	if pending.is_empty(): return changed
	keys=pending.keys()
	var cursor := posmod(int(c.get("link_ranked_intro_cursor",0)),keys.size())
	for i in range(mini(2,keys.size())):
		var key: String=str(keys[(cursor+i)%keys.size()])
		c["link_ranked_intro_cursor"]=(cursor+i+1)%keys.size()
		if not pending.has(key): continue
		var candidate: Dictionary=pending[key]
		var a := str(candidate.get("a",""))
		var b := str(candidate.get("b",""))
		var owner := str(candidate.get("sender",""))
		if owner not in [a,b] or owner=="you" or a==b or b=="you" or a=="you" or LinkConsent._link_restricted(c,a,b):
			pending.erase(key)
			changed=true
			continue
		var peer := b if owner==a else a
		var own := existing_state(c,owner)
		var other := existing_state(c,peer)
		if peer in own.get("contacts",[]) or owner in other.get("contacts",[]) or own.get("dm_threads",{}).has(peer) or other.get("dm_threads",{}).has(owner):
			pending.erase(key)
			changed=true
			continue
		if not _intro_valid(c,a,str(candidate.get("a_uid",""))) or not _intro_valid(c,b,str(candidate.get("b_uid",""))) or not _intro_pair_valid(c,a,b,day):
			pending.erase(key)
			changed=true
			continue
		if now-int(own.get("last_ranked_intro",-10080))<10080 or now-int(other.get("last_ranked_intro",-10080))<10080: continue
		if own.get("contacts",[]).size()>=CONTACT_LIMIT or other.get("contacts",[]).size()>=CONTACT_LIMIT: continue
		if presence(c,owner)!="ONLINE" or presence(c,peer)!="ONLINE": continue
		var messages := ["Привет! Хорошо сыграли, давай оставаться на связи в LINK.","Привет, приятно было играть вместе. Будем на связи?","Привет! Давай общаться здесь, даже когда не играем."]
		var line: String=messages[posmod((key+str(day)).hash(),messages.size())]
		if send(c,peer,line,owner):
			var sent := existing_state(c,owner)
			var received := existing_state(c,peer)
			if not sent.is_empty(): sent["last_ranked_intro"]=now
			if not received.is_empty(): received["last_ranked_intro"]=now
			pending.erase(key)
			return true
	return changed

# Advance personal trust only when both sides have a new positive, paired
# read message. Repeated reads and old messages cannot manufacture trust.
static func _grow_link_trust(c: Dictionary,owner: String,peer: String,now: int) -> bool:
	if owner=="you" or owner==peer or LinkConsent._link_restricted(c,owner,peer): return false
	var own := existing_state(c,owner)
	var other := existing_state(c,peer)
	if own.is_empty() or other.is_empty(): return false
	var history := SocialEvents.exchange_summary(owner,peer,own,other,now)
	var evidence := mini(int(history.get("last_positive_sent",-1)),int(history.get("last_positive_received",-1)))
	if evidence<maxi(0,now-7*1440) or not bool(history.get("reciprocal",false)): return false
	var day := floori(float(now)/1440.0)+1
	var changed := false
	for pair in [[own,peer],[other,owner]]:
		var s: Dictionary=pair[0]
		var id := str(pair[1])
		var bond := Dialogue.bond(s,id)
		if int(bond.get("last_link_trust_day",-1))>=day or int(bond.get("last_link_trust_minute",-1))>=evidence: continue
		if int(bond.get("tension",0))>=35 or now<int(bond.get("silence_until",-1)): continue
		bond["trust"]=mini(100,int(bond.get("trust",40))+3)
		bond["last_link_trust_day"]=day
		bond["last_link_trust_minute"]=evidence
		changed=true
	return changed

# A real NPC may save a known person after a reciprocal read exchange.
# The human address book is never written by the autonomous policy.
static func _save_known_npc_contact(c: Dictionary,s: Dictionary,owner: String,peer: String,now: int) -> bool:
	if owner=="you" or owner==peer or peer in s.get("contacts",[]) or s.get("contacts",[]).size()>=CONTACT_LIMIT: return false
	if now-int(s.get("last_auto_contact",-1440))<1440 or LinkConsent._link_restricted(c,owner,peer): return false
	var bond: Variant=s.get("bonds",{}).get(peer,{})
	if not bond is Dictionary or int(bond.get("trust",40))<55 or int(bond.get("tension",0))>=30: return false
	if now<int(bond.get("silence_until",-1)) or not reciprocal(c,owner,peer): return false
	if not set_contact(c,peer,true,owner): return false
	s["last_auto_contact"]=now
	return true

static func tick(c: Dictionary) -> bool:
	var changed := _tick_ranked_intro(c)
	changed=DisclosureMemory.process_pending(c,Dialogue.minute(c),func(recipient: String,subject: String) -> String: return _disclosure_read_status(c,recipient,subject)) or changed
	var root: Variant=c.get(KEY)
	if not root is Dictionary or root.get("version")!=VERSION or not root.get("people") is Dictionary: return changed
	if not root.get("pending_owners") is Array: root["pending_owners"]=[]
	var pending: Array=root["pending_owners"]
	# Process only inboxes with actual outstanding messages, not the roster.
	for raw in pending.duplicate():
		var owner := str(raw)
		var s := existing_state(c,owner)
		if s.is_empty() or s["delayed_dm"].is_empty():
			pending.erase(raw)
			continue
		var before := int(s["dialogue_serial"])
		if Dialogue.tick(c,s,func(id: String) -> String: return presence(c,id),func(id: String) -> Dictionary: return _context(c,s,id,owner),func(id: String,serial: int,at: int): _sync_deferred_read(c,owner,id,serial,at)):
			_stamp_new(c,s,owner,before)
			changed=true
		if s["delayed_dm"].is_empty(): pending.erase(raw)
	var before_read := int(root.get("last_private_read",-1))
	var initiated := _initiative(c,root)
	return initiated or changed or int(root.get("last_private_read",-1))!=before_read

static func known(c: Dictionary,s: Dictionary) -> Array:
	var ids: Array=[]
	for source in [s.get("contacts",[]),s.get("dm_threads",{}).keys(),s.get("blocked",[]),s.get("muted",[])]:
		for raw in source:
			if raw is String and not raw in ids and not author(c,raw,true).is_empty(): ids.append(raw)
	return ids

static func search(c: Dictionary,query: String) -> Array:
	var needle := query.strip_edges().to_lower()
	if needle.length()<2: return []
	var results: Array=[]
	for p in c.get("faceit_players",[]):
		if not p is Dictionary: continue
		var a := Identity.npc_author(str(p.get("id","")),p)
		if not a.is_empty() and str(a["name"]).to_lower().contains(needle): results.append(a)
	for tag in ScoutStaff.STAFF:
		var staff:=ScoutStaff.for_club(str(tag))
		var id:=str(staff["id"])
		if not (str(staff["name"])+" "+str(staff["club"])+" "+str(staff["job"])).to_lower().contains(needle): continue
		if not LinkConsent._link_restricted(c,"you",id): results.append(Identity.npc_author(id,staff))
	results.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return str(a["name"]).naturalnocasecmp_to(str(b["name"]))<0 if a["name"]!=b["name"] else str(a["id"])<str(b["id"]))
	return results.slice(0,40)


# A saved address alone is not a friendship. Both parties must have actually
# exchanged messages; no competitive friend or account is imported.
static func contact_history(c: Dictionary,owner: String,peer: String) -> Dictionary:
	return SocialEvents.exchange_summary(owner,peer,existing_state(c,owner),existing_state(c,peer),Dialogue.minute(c))

static func reciprocal(c: Dictionary,owner: String,peer: String) -> bool:
	return bool(contact_history(c,owner,peer)["reciprocal"])

static func group_contact(c: Dictionary,id: String,minimum_trust: int=35) -> bool:
	if ScoutStaff.is_scout(id): return false
	var s:=existing_state(c)
	if s.is_empty() or not reciprocal(c,"you",id) or not can_message(c,id): return false
	var bond: Dictionary=s["bonds"].get(id,{})
	return int(bond.get("trust",40))>=minimum_trust and int(bond.get("tension",0))<35

# Sparse rotation over materialized LINK inboxes only, once per game hour.
# A quiet existing relationship can trigger a real NPC-authored check-in;
# no new contacts or automatic messages from the human are created.
static func _initiative(c: Dictionary,root: Dictionary) -> bool:
	var now:=Dialogue.minute(c)
	var hour:=floori(float(now)/60.0)
	if hour<=int(root.get("initiative_hour",-1)): return false
	root["initiative_hour"]=hour
	var people: Dictionary=root["people"]
	var owners:=people.keys()
	if owners.is_empty(): return false
	var cursor:=posmod(int(root.get("initiative_cursor",0)),owners.size())
	for i in range(mini(4,owners.size())):
		var uid:=str(owners[(cursor+i)%owners.size()])
		root["initiative_cursor"]=(cursor+i+1)%owners.size()
		if not uid.begins_with("link:npc_"): continue
		var owner:=uid.trim_prefix("link:")
		var s:=existing_state(c,owner)
		if s.is_empty() or author(c,owner).is_empty(): continue
		var peers: Array=s["dm_threads"].keys()
		if peers.is_empty(): continue
		var index:=posmod(int(s.get("read_peer_cursor",0)),peers.size())
		s["read_peer_cursor"]=(index+1)%peers.size()
		var peer:=str(peers[index])
		var read_peer:=peer
		# Prefer a recent unread thread over an arbitrary old contact; inspect
		# a bounded window, not the entire address book.
		var best_score:=-1
		for offset in range(mini(6,peers.size())):
			var candidate:=str(peers[(index+offset)%peers.size()])
			if not can_message(c,candidate,owner): continue
			var count:=Dialogue.unread(s,candidate)
			if count<=0: continue
			var relation: Dictionary=s["bonds"].get(candidate,{})
			var score:=mini(count,6)*4+int(relation.get("trust",40))-int(relation.get("tension",0))
			if candidate in s.get("contacts",[]): score+=8
			if score>best_score:
				read_peer=candidate
				best_score=score
		# Read received messages during an existing online LINK visit, even
		# when the seven-day initiative cooldown prevents a new check-in.
		# This is not a synthetic answer and never reads for the human.
		var status:=presence(c,owner)
		var personality:=Dialogue.traits(owner)
		var attention=load("res://scripts/npc_chat_attention.gd")
		var relationship: Dictionary=s["bonds"].get(read_peer,{})
		if best_score>=0 and can_message(c,read_peer,owner) and attention.visit(owner,"link:"+read_peer,status,now,personality,relationship):
			var visible: Array=[]
			for msg in Dialogue.thread_messages(s,read_peer):
				if Dialogue.owner_read(s,read_peer,msg): continue
				var serial:=int(msg.get("serial",0))
				if serial>0 and attention.mature(owner,"link:"+read_peer,int(msg.get("minute",now)),now,serial,status):
					visible.append(serial)
					if visible.size()>=int(attention.budget(status,personality)): break
			if not visible.is_empty() and mark_visible(c,read_peer,visible,owner): root["last_private_read"]=now
		# Keep the round-robin relationship candidate independent of unread
		# priority. A busy unread thread must not starve other saved contacts.
		if status=="ONLINE" and _grow_link_trust(c,owner,peer,now): return true
		if status=="ONLINE" and _save_known_npc_contact(c,s,owner,peer,now): return true
		if status=="ONLINE" and not ScoutStaff.is_scout(owner) and peer in s.get("contacts",[]) and LinkConsent.consider_link_reconnect(c,owner,peer,int(c.get("day",1))): return true
		if now-int(s.get("last_private_initiative",-10000))<10080: continue
		if not reciprocal(c,owner,peer): continue
		var history: Array=s["dm_threads"].get(peer,[])
		if history.is_empty() or now-int(history[0].get("minute",now))<4320: continue
		var rel: Dictionary=s["bonds"].get(peer,{})
		if int(rel.get("trust",40))<35 or int(rel.get("tension",0))>=35 or now<int(rel.get("silence_until",-1)): continue
		if peer=="you" and now-int(root.get("last_player_initiative",-10000))<4320: continue
		var traits:=Dialogue.traits(owner)
		if posmod((uid+peer+str(hour)+"/checkin").hash(),100)>=1+floori(float(traits["sociability"])/25.0): continue
		if not can_message(c,peer,owner) or presence(c,owner)!="ONLINE": continue
		# For NPC-NPC conversations leave the existing reply policy in charge;
		# no auto-answer on behalf of the player.
		if peer!="you" and presence(c,peer)!="ONLINE": continue
		# Choose a new opener only after the existing weekly, relationship
		# and availability checks passed. Do not generate any extra visits.
		var text:=ScoutChat.opener(owner,int(c.get("day",1)),int(rel.get("scout_friend_since",0))>0,c) if ScoutStaff.is_scout(owner) else Dialogue.Moments.Turns.opener("CHECKIN",(uid+str(hour)).hash(),history,peer)
		if send(c,peer,text,owner):
			s["last_private_initiative"]=now
			if peer=="you": root["last_player_initiative"]=now
			return true
	return false


static func mark_visible(c: Dictionary,id: String,serials: Array,owner: String="you") -> bool:
	var s:=existing_state(c,owner)
	if s.is_empty() or not s["dm_threads"].has(id): return false
	var now:=Dialogue.minute(c)
	# The display projection deduplicates local serials. Receipt validation
	# must see both saved indexes, including contradictory copies, while
	# still limiting exposure to the serials actually visible to the reader.
	var selected: Array=[]
	for ledger in [s["dm_threads"].get(id,[]),s["dialogue_feed"]]:
		if not ledger is Array: continue
		for row in ledger:
			if not row is Dictionary or row.get("id")!=id or row.get("source")!="DIRECT": continue
			var serial := SocialEvents._integer(row.get("serial"))
			if serial>0 and serial in serials: selected.append(row)
	if selected.is_empty(): return false
	var confirmed: Array=[]
	var changed:=Dialogue.mark_visible(s,id,serials,now,{},confirmed)
	# A saved owner-read flag is not proof this invocation validated the
	# message. Only propagate serials explicitly accepted by the validator.
	selected=selected.filter(func(row): return SocialEvents._integer(row.get("serial")) in confirmed and Dialogue.owner_read(s,id,row) and SocialEvents._integer(row.get("owner_read_minute"))==now)
	var other:=existing_state(c,id)
	if not other.is_empty() and not selected.is_empty():
		changed=SocialEvents.mark_receipts(c,owner,id,selected,other["dm_threads"].get(owner,[]),other["dialogue_feed"],now,func(incoming: Dictionary,outgoing: Dictionary):
			_resolve_profile_request(c,owner,id,incoming,outgoing)
			if owner!="you": Dialogue._cancel_previous_if_withdrawn(other,owner,int(outgoing.get("serial",-1)),now))>0 or changed
	return changed


# A deferred first visit changes the sender's delivery before a reply exists.
# Mirror only the authenticated original receipt, not the whole conversation.
static func _sync_deferred_read(c: Dictionary,owner: String,reader: String,serial: int,at: int) -> void:
	if reader=="you" or not can_message(c,reader,owner): return
	var own:=existing_state(c,owner)
	var other:=existing_state(c,reader)
	if own.is_empty() or other.is_empty(): return
	var sent: Dictionary={}
	for row in Dialogue.thread_messages(own,reader):
		if row.get("source")=="PLAYER" and int(row.get("serial",-1))==serial and row.get("delivery")=="READ":
			sent=row
			break
	if sent.is_empty(): return
	for row in Dialogue.thread_messages(other,owner):
		if SocialEvents.paired(reader,owner,row,sent,at).is_empty(): continue
		mark_visible(c,owner,[int(row.get("serial",0))],reader)
		break
