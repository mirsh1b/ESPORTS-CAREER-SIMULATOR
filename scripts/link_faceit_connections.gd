extends "res://scripts/link_faceit_connections/common.gd"

const Connections = preload("res://scripts/link_faceit_connections/connections.gd")

# A settled friendship-motivated match is the trigger, not a queue preview.
# The same chosen friend must actually have played on the same side, with
# valid frozen identities. No new roll, contact or public announcement.
static func _played_with_friend(lobby: Dictionary,id: String,slot: String,uid: String,friend: String) -> bool:
	var stamps: Variant=lobby.get("_identity_at_start")
	if not stamps is Dictionary: return false
	var own: Variant=stamps.get(slot)
	if not own is Dictionary or own.get("operator_id")!=id or own.get("owner_id")!=id or own.get("slot")!=slot or own.get("account_uid")!=uid: return false
	for side in ["ours","theirs"]:
		var team: Variant=lobby.get(side)
		if not team is Array or team.size()!=5: continue
		var self_present := false
		var friend_present := false
		for member in team:
			if not member is Dictionary or not member.get("id") is String: continue
			var member_id: String=member["id"]
			if member_id==slot: self_present=true
			var stamp: Variant=stamps.get(member_id)
			if stamp is Dictionary and stamp.get("operator_id")==friend and stamp.get("owner_id")==friend and stamp.get("account_uid") is String and not str(stamp["account_uid"]).is_empty(): friend_present=true
		if self_present and friend_present: return true
	return false

# Restriction checks read only existing person-owned inboxes. They must not
# allocate contacts or bypass a mute/block because a FACEIT friendship exists.
static func _link_restricted(c: Dictionary,id: String,peer: String) -> bool:
	var root: Variant=c.get("link_private_inbox")
	if root==null: return false
	if not root is Dictionary or root.get("version")!=1 or not root.get("people") is Dictionary: return true
	for pair in [[id,peer],[peer,id]]:
		var owner_uid := Identity.uid_for(str(pair[0]))
		if not root["people"].has(owner_uid): continue
		var inbox: Variant=root["people"][owner_uid]
		if not inbox is Dictionary or inbox.get("owner_uid")!=owner_uid: return true
		for field in ["blocked","muted"]:
			var values: Variant=inbox.get(field)
			if not values is Array or pair[1] in values: return true
	return false

# One decision per recipient/UID. Unplayed, cancelled and generated matches
# cannot grant access; callers invoke this only after real settlement.
static func consider_alt_disclosure(c: Dictionary,p: Dictionary,intent: Dictionary,day: int,lobby: Dictionary={}) -> void:
	if day<1 or bool(c.get("_world_generation_active",false)) or intent.get("reason")!="FRIENDS" or int(intent.get("day",0))!=day: return
	var id := str(p.get("id",""))
	var slot := str(intent.get("account",""))
	var friend := str(intent.get("friend",""))
	if friend.is_empty() or friend==id: return
	if not _trusted_link_peer(c,id,friend,day) or _link_restricted(c,id,friend): return
	var target := Connections.recipient_uid(c,friend)
	if target.is_empty(): return
	var raw: Variant=c.get("faceit_accounts",{}).get("npc",{}).get(slot)
	if not raw is Dictionary: return
	var uid := str(raw.get("account_uid",slot))
	if not _played_with_friend(lobby,id,slot,uid,friend): return
	var row := Connections._alias_row(c,id,slot,uid)
	if row.is_empty() or row.is_read_only() or bool(row.get("link_auto_disclosure_disabled",false)): return
	var decisions: Variant=row.get("link_disclosure_decisions",{})
	if not decisions is Dictionary or decisions.has(target): return
	if not Connections.eligible(c,id,slot,uid): return
	# Respect a previous disconnect even for a different friend.
	if not row.has("link_private_uid"):
		if not decisions.is_empty() or not Connections.change_npc_alt(c,id,slot,uid,"CONNECT"): return
	Connections.share_npc_alt(c,id,slot,uid,friend,true)

# Only return a physical person after an exact current-account permission check.
# Do not use the alias's textual owner prefix as identity evidence.
static func linked_alias_person(c: Dictionary,profile: Dictionary,viewer: String="you") -> String:
	var slot := str(profile.get("id",""))
	if not bool(profile.get("is_alias",false)) or not slot.begins_with("npc_alt_"): return ""
	var state: Variant=c.get("faceit_accounts",{})
	if not state is Dictionary or not state.get("npc") is Dictionary: return ""
	var row: Variant=state["npc"].get(slot)
	if not row is Dictionary: return ""
	var uid := str(profile.get("account_uid",slot))
	var id := str(row.get("owner",""))
	return id if Connections.npc_alt_visible(c,id,slot,uid,viewer) else ""

# Detached presentation rows: no owner fields, grant maps or unlinked aliases.
static func visible_npc_alts(c: Dictionary,id: String,viewer: String,verification: Variant=null) -> Array:
	var out: Array=[]
	var state: Variant=c.get("faceit_accounts",{})
	if not state is Dictionary or not state.get("npc") is Dictionary: return out
	for key in state["npc"]:
		var row: Variant=state["npc"][key]
		if not row is Dictionary or row.get("owner")!=id: continue
		var slot := str(key)
		var uid := str(row.get("account_uid",slot))
		# Reuse one verified ledger for every candidate in this synchronous read.
		if row.get("link_consent_owner")!=id or row.get("link_private_uid")!=uid: continue
		if not (viewer==id or row.get("link_public_uid")==uid or Connections._shared_with(c,row,uid,viewer)): continue
		if not verification is Dictionary: verification=_verified_snapshot(c)
		if not Connections.npc_alt_visible(c,id,slot,uid,viewer,verification): continue
		out.append({"slot":slot,"uid":uid,"name":str(row.get("name","FACEIT")),"elo":int(row.get("elo",650)),"matches":int(row.get("matches",0)),"public":row.get("link_public_uid")==uid})
	return out

# Shared relationship gate for voluntary consent. A friendship is never
# account ownership evidence and reading a message is not a grant by itself.
static func _trusted_friend(p: Dictionary,friend: String,day: int) -> bool:
	var life: Variant=p.get("career_life",{})
	if not life is Dictionary: return false
	var bonds: Variant=life.get("social_bonds",{})
	if not bonds is Dictionary: return false
	var bond: Variant=bonds.get(friend,{})
	if not bond is Dictionary or bond.get("status")!="FRIEND": return false
	var trust: Variant=bond.get("trust",0)
	if not (trust is int or trust is float) or not is_finite(float(trust)) or float(trust)<55.0: return false
	return int(bond.get("tension",0))<35 and int(bond.get("cooldown",0))<=day and int(bond.get("last_day",0))>=maxi(1,day-30) and int(bond.get("last_day",0))<=day

# A person-local LINK relationship is an independent route to trust for both
# human and NPC contacts. Require the recipient's existing trust, real
# reciprocal read exchanges and current restrictions, not the sender's trust
# or an unverified FACEIT friend list. No new relationship scores are awarded.
static func _trusted_link_peer(c: Dictionary,id: String,peer: String,day: int) -> bool:
	var root: Variant=c.get("link_private_inbox")
	if not root is Dictionary or root.get("version")!=1 or not root.get("people") is Dictionary: return false
	var own: Variant=root["people"].get(Identity.uid_for(id))
	var other: Variant=root["people"].get(Identity.uid_for(peer))
	if not own is Dictionary or not other is Dictionary or own.get("owner_uid")!=Identity.uid_for(id) or other.get("owner_uid")!=Identity.uid_for(peer): return false
	for pair in [[own,peer],[other,id]]:
		for key in ["blocked","muted"]:
			var restrictions: Variant=pair[0].get(key)
			if not restrictions is Array or pair[1] in restrictions: return false
	var bonds: Variant=own.get("bonds")
	if not bonds is Dictionary: return false
	var bond: Variant=bonds.get(peer)
	if not bond is Dictionary: return false
	var trust: Variant=bond.get("trust",0)
	var tension: Variant=bond.get("tension",100)
	if not (trust is int or trust is float) or not (tension is int or tension is float) or not is_finite(float(trust)) or not is_finite(float(tension)) or float(trust)<55.0 or float(tension)>=35.0: return false
	var calendar: Variant=c.get("calendar")
	if not calendar is Dictionary or int(c.get("day",0))!=day: return false
	var minute: Variant=calendar.get("minute")
	if not (minute is int or minute is float) or not is_finite(float(minute)) or float(minute)<0.0 or float(minute)>=1440.0: return false
	var now: int=(day-1)*1440+int(minute)
	if int(bond.get("silence_until",-1))>now: return false
	var history := SocialEvents.exchange_summary(id,peer,own,other,now)
	var last := int(history.get("last_message_minute",-1))
	return bool(history.get("reciprocal",false)) and last>=maxi(0,now-30*1440) and last<=now

# Optional private reconnection after replacing a main account. A personal
# LINK contact can survive the sale, but only the owner may disclose the new UID.
static func consider_link_reconnect(c: Dictionary,id: String,peer: String,day: int) -> bool:
	if id=="you" or id==peer or day<1 or bool(c.get("_world_generation_active",false)): return false
	if posmod((id+":"+peer+":"+str(day)+"/reconnect").hash(),100)>=4: return false
	var root: Variant=c.get("link_private_inbox")
	if not root is Dictionary or not root.get("people") is Dictionary: return false
	var own: Variant=root["people"].get(Identity.uid_for(id))
	var other: Variant=root["people"].get(Identity.uid_for(peer))
	if not own is Dictionary or not other is Dictionary: return false
	if not peer in own.get("contacts",[]) or not id in other.get("contacts",[]): return false
	if not _trusted_link_peer(c,id,peer,day): return false
	var recipient := Connections.recipient_uid(c,peer)
	if recipient.is_empty(): return false
	for p in c.get("faceit_players",[]):
		if not p is Dictionary or p.get("id")!=id or p.is_read_only(): continue
		var uid := primary_uid(p)
		# Do not auto-reveal any ordinary hidden account. Only a genuinely new
		# primary account with a dated registration or purchase is eligible.
		var created := int(p.get("link_reconnect_since",0))
		if p.get("link_reconnect_acquired_uid")!=uid or uid=="faceit_primary_"+id or created<=0 or day-created<2 or day-created>30: return false
		if p.get("link_primary_auto_disabled_uid")==uid or npc_connected(p): return false
		var decisions: Variant=p.get("link_primary_disclosure_decisions",{})
		if not decisions is Dictionary or decisions.get(recipient)==uid: return false
		# The relationship must have existed before the new account.
		var before := (created-1)*1440
		var history: Variant=own.get("dm_threads",{}).get(peer,[])
		if not history is Array or not history.any(func(row): return row is Dictionary and int(row.get("minute",before))<before and row.get("author_link_uid") in [Identity.uid_for(id),Identity.uid_for(peer)]): return false
		if not Connections.eligible(c,id,id,uid): return false
		if p.get("link_faceit_private_uid")!=uid:
			# Never override a previous explicit hide/disconnect or replace
			# the consent of another account.
			if not str(p.get("link_faceit_private_uid","")).is_empty(): return false
			if not decisions.is_empty() or not Connections.change_npc(c,id,uid,"CONNECT"): return false
		elif p.get("link_reconnect_auto_uid")!=uid:
			# Manually connected or hidden accounts stay private unless
			# the owner makes an explicit disclosure.
			return false
		if not Connections.share_npc(c,id,uid,peer,true): return false
		p["link_reconnect_auto_uid"]=uid
		return true
	return false

# Explicit intent only: never infer a disclosure from a generic conversation.
static func is_primary_request(raw: String) -> bool:
	var request := raw.strip_edges().to_lower().replace("ё","е")
	for ch in ["?","!",".",",",":",";","…","\n","\t"]: request=request.replace(ch," ")
	request=" ".join(request.split(" ",false)).trim_prefix("пожалуйста ").trim_suffix(" пожалуйста")
	return request in ["скинь свой фейсит","скинь свой фэйсит","скинь свой faceit","скинь фейсит","скинь фэйсит","скинь faceit","скинешь свой фейсит","скинешь свой фэйсит","скинешь свой faceit","скинь свой профиль фейсит","скинь свой профиль faceit","покажи свой профиль faceit","покажи свой профиль фейсит","покажи свой профиль фэйсит","можно твой faceit","можно твой фейсит","можно твой фэйсит","дай свой фейсит","дай свой faceit","send your faceit profile","show me your faceit profile","can i see your faceit profile"]

# Capture the account at delivery, only in the recipient's private inbox.
# A delayed reply cannot silently select a replacement or purchased account.
static func primary_request_uid(c: Dictionary,id: String) -> String:
	if id=="you" or id.is_empty(): return ""
	for p in c.get("faceit_players",[]):
		if not p is Dictionary or p.get("id")!=id: continue
		var uid := primary_uid(p)
		return uid if Connections.eligible(c,id,id,uid) else ""
	return ""

# An actual addressed, read LINK request, not a random daily reveal. The inbox
# validates paired message copies and the delivery-time account UID.
static func consider_primary_request(c: Dictionary,id: String,peer: String,raw: String,day: int,expected_uid: String="") -> bool:
	if id=="you" or id==peer or day<1 or expected_uid.is_empty() or not is_primary_request(raw) or _link_restricted(c,id,peer): return false
	var recipient := Connections.recipient_uid(c,peer)
	if recipient.is_empty(): return false
	for p in c.get("faceit_players",[]):
		if not p is Dictionary or p.get("id")!=id or p.is_read_only(): continue
		if not _trusted_link_peer(c,id,peer,day): return false
		var uid := primary_uid(p)
		if uid!=expected_uid or p.get("link_primary_auto_disabled_uid")==uid or not Connections.eligible(c,id,id,uid): return false
		var decisions: Variant=p.get("link_primary_disclosure_decisions",{})
		if not decisions is Dictionary or decisions.get(recipient)==uid: return false
		if npc_connected(p): return false
		if p.get("link_faceit_private_uid")!=uid:
			if not Connections.change_npc(c,id,uid,"CONNECT"): return false
		return Connections.share_npc(c,id,uid,peer,true)
	return false

# Consent is current access, not an archive fact or transferable account asset.
static func strip_account_consent(row: Dictionary) -> void:
	for key in ["link_private_uid","link_public_uid","link_disclosure","link_consent_owner","link_disclosure_decisions","link_auto_disclosure_disabled","link_faceit_private_uid","link_faceit_public_uid","link_faceit_team_auto_uid","link_faceit_team_auto_private_uid","link_primary_disclosure_decisions","link_primary_auto_disabled_uid"]:
		row.erase(key)

static func is_faceit_request(raw: String) -> bool:
	var value := raw.strip_edges().to_lower().replace("ё","е")
	for ch in ["?","!",".",",",":",";"]:
		value=value.replace(ch," ")
	value=" ".join(value.split(" ",false))
	value=value.trim_prefix("пожалуйста ").trim_suffix(" пожалуйста")
	return value in ["скинешь свой профиль link","скинешь свой профиль линк","скинешь свой link","скинешь свой линк","скинешь link","скинешь линк","скинь link","скинь линк","скинь свой link","скинь свой линк","скинь свой профиль link","скинь свой профиль линк","дай свой link","дай свой линк","дай link","дай линк","можно твой link","можно твой линк","можно твой профиль link","можно твой профиль линк","покажи свой профиль link","покажи свой профиль линк","поделись своим link","поделись своим линком"]

static func faceit_profile_uid(profile: Dictionary) -> String:
	var slot := str(profile.get("id",""))
	if slot.is_empty() or slot=="you": return ""
	return str(profile.get("account_uid",slot)) if slot.begins_with("npc_alt_") else primary_uid(profile)

static func faceit_link_open(c: Dictionary,profile: Dictionary) -> bool:
	if faceit_profile_uid(profile).is_empty(): return false
	if str(profile.get("id","")).begins_with("npc_alt_"):
		return not linked_alias_person(c,profile).is_empty()
	return Connections.visible(c,profile)

# The cooldown belongs to the requesting LINK identity and exact FACEIT UID,
# not to a disposable sender slot. Read legacy records in inactive accounts
# too; a new request persists the cooldown separately from account inventory.
static func _request_key(uid: String,recipient: String) -> String:
	return JSON.stringify([uid,recipient]).sha256_text()

static func _request_minute(row: Variant,now: int) -> int:
	if not row is Dictionary: return -1
	var sent: Variant=row.get("minute")
	if not (sent is int or sent is float) or not is_finite(float(sent)) or float(sent)!=floor(float(sent)): return -1
	if float(sent)<0.0 or float(sent)>float(now) or float(now)-float(sent)>=FACEIT_REQUEST_COOLDOWN: return -1
	return int(sent)

static func _local_faceit_request(s: Dictionary,id: String,uid: String,recipient: String,now: int) -> Dictionary:
	var bonds: Variant=s.get("bonds",{})
	if not bonds is Dictionary: return {}
	var relation: Variant=bonds.get(id,{})
	if not relation is Dictionary: return {}
	var last: Variant=relation.get(FACEIT_REQUEST_FIELD,{})
	if not last is Dictionary or last.get("uid")!=uid or last.get("recipient")!=recipient or _request_minute(last,now)<0: return {}
	return last

static func _latest_faceit_request(c: Dictionary,s: Dictionary,id: String,uid: String,recipient: String,now: int) -> int:
	var latest:=_request_minute(_local_faceit_request(s,id,uid,recipient,now),now)
	var ledger: Variant=c.get(FACEIT_REQUEST_LEDGER,{})
	if ledger is Dictionary:
		latest=maxi(latest,_request_minute(ledger.get(_request_key(uid,recipient)),now))
	var accounts: Variant=c.get("faceit_accounts",{})
	if not accounts is Dictionary or not accounts.get("own") is Dictionary: return latest
	for slot in accounts["own"]:
		if slot==accounts.get("active"): continue
		var account: Variant=accounts["own"][slot]
		if not account is Dictionary or not account.get("data") is Dictionary: continue
		var social: Variant=account["data"].get("faceit_social")
		if social is Dictionary:
			latest=maxi(latest,_request_minute(_local_faceit_request(social,id,uid,recipient,now),now))
	return latest

static func _record_faceit_request(c: Dictionary,uid: String,recipient: String,now: int) -> void:
	if c.is_read_only(): return
	var raw: Variant=c.get(FACEIT_REQUEST_LEDGER,{})
	var ledger: Dictionary=raw.duplicate() if raw is Dictionary else {}
	for key in ledger.keys():
		if _request_minute(ledger[key],now)<0: ledger.erase(key)
	ledger[_request_key(uid,recipient)]={"minute":now}
	c[FACEIT_REQUEST_LEDGER]=ledger

static func faceit_request_info(c: Dictionary,s: Dictionary,id: String,profile: Dictionary,now: int) -> Dictionary:
	if faceit_link_open(c,profile): return {"state":"OPEN","remaining":0}
	var recipient:=Connections.recipient_uid(c,"you")
	if recipient.is_empty(): return {"state":"REGISTER","remaining":0}
	var uid:=faceit_profile_uid(profile)
	if uid.is_empty(): return {"state":"UNAVAILABLE","remaining":0}
	var sent:=_latest_faceit_request(c,s,id,uid,recipient,now)
	if sent<0: return {"state":"ASK","remaining":0}
	var remaining:=FACEIT_REQUEST_COOLDOWN-(now-sent)
	var local:=_local_faceit_request(s,id,uid,recipient,now)
	if local.is_empty() or _request_minute(local,now)!=sent:
		return {"state":"COOLDOWN","remaining":remaining,"other_account":true}
	# Only the player's delivered messages and receipts inform the interface.
	# Persist a terminal phase so a busy thread cannot forget a response.
	var phase:=str(local.get("phase",""))
	var serial:=int(local.get("serial",-1))
	var history: Variant=s.get("dm_threads",{}).get(id,[])
	if phase not in ["WITHDRAWN","ANSWERED"] and history is Array and serial>0:
		for row in history:
			if not row is Dictionary or row.get("id")!=id: continue
			if row.get("source")=="DIRECT" and int(row.get("reply_to_serial",-2))==serial:
				phase="ANSWERED"
				break
			if row.get("source")=="PLAYER" and int(row.get("serial",-2))==serial and row.get("delivery")=="READ": phase="READ"
	if phase in ["WITHDRAWN","ANSWERED"]:
		return {"state":"COOLDOWN","remaining":remaining,"phase":phase}
	if now-sent<FACEIT_REQUEST_LIFETIME:
		return {"state":"WAIT","remaining":remaining,"phase":"READ" if phase=="READ" else "SENT"}
	return {"state":"COOLDOWN","remaining":remaining,"phase":"EXPIRED"}

static func faceit_request_state(c: Dictionary,s: Dictionary,id: String,profile: Dictionary,now: int) -> String:
	return str(faceit_request_info(c,s,id,profile,now)["state"])

static func faceit_request_wait_text(minutes: int) -> String:
	var days:=floori(float(minutes)/1440.0)
	var hours:=floori(float(minutes%1440)/60.0)
	var rest:=minutes%60
	if days>0: return "%d д. %d ч."%[days,hours]
	if hours>0: return "%d ч. %d мин."%[hours,rest]
	return "%d мин."%maxi(1,rest)

# An old success message may not open a newly purchased/replaced account.
# Only the current header can offer an independently authorized new profile.
static func faceit_shared_message_open(c: Dictionary,profile: Dictionary,msg: Dictionary) -> bool:
	var frozen: Variant=msg.get("_identity_comm_pair")
	var communication=load("res://scripts/identity_communication.gd")
	if not communication.valid_pair(frozen) or frozen["contact"]!=faceit_profile_uid(profile) or frozen["human"]!=communication.active_uid(c): return false
	return faceit_link_open(c,profile)

static func faceit_request_can_wait(outgoing: Dictionary) -> bool:
	var marker: Variant=outgoing.get(FACEIT_REQUEST_FIELD)
	return marker is Dictionary and marker.get("status")=="ASK"

# Called only by the delivery path after the response/withdrawal is recorded.
# Never infer a terminal state from the NPC's private reply schedule.
static func finish_faceit_request(s: Dictionary,id: String,serial: int,phase: String,now: int) -> void:
	if phase not in ["ANSWERED","WITHDRAWN"] or serial<1: return
	var relation: Variant=s.get("bonds",{}).get(id,{})
	if not relation is Dictionary: return
	var last: Variant=relation.get(FACEIT_REQUEST_FIELD,{})
	if not last is Dictionary or last.is_read_only() or int(last.get("serial",-1))!=serial or _request_minute(last,now)<0: return
	if last.get("phase") in ["ANSWERED","WITHDRAWN"]: return
	last["phase"]=phase

# Capture recipient LINK registration and the frozen contact account when
# sending. A second request cannot replace an outstanding request's consent.
static func capture_faceit_request(c: Dictionary,s: Dictionary,id: String,outgoing: Dictionary,relation: Dictionary) -> void:
	var pair: Variant=outgoing.get("_identity_comm_pair")
	var recipient:=Connections.recipient_uid(c,"you")
	var communication=load("res://scripts/identity_communication.gd")
	var status:="REGISTER" if recipient.is_empty() else "INVALID"
	if not recipient.is_empty() and communication.valid_pair(pair):
		var uid:=str(pair["contact"])
		var now:=int(outgoing["minute"])
		status="COOLDOWN" if _latest_faceit_request(c,s,id,uid,recipient,now)>=0 else "ASK"
		if status=="ASK":
			relation[FACEIT_REQUEST_FIELD]={"uid":uid,"recipient":recipient,"serial":outgoing["serial"],"minute":now}
			_record_faceit_request(c,uid,recipient,now)
	outgoing[FACEIT_REQUEST_FIELD]={"status":status,"recipient":recipient,"epoch":_request_epoch(c)}

# Only called at a genuine reply boundary (immediate read or delayed read
# with matching thread/feed). A request never grants trust or creates a friend.
static func answer_faceit_request(c: Dictionary,s: Dictionary,slot: String,outgoing: Dictionary,relation: Dictionary,context: Dictionary,now: int) -> Dictionary:
	var marker: Variant=outgoing.get(FACEIT_REQUEST_FIELD)
	if not marker is Dictionary or not is_faceit_request(str(outgoing.get("text",""))): return {"ru":"Не сейчас, давай лучше пообщаемся."}
	if marker.get("status")=="REGISTER": return {"ru":"Сначала создай свой профиль LINK, тогда сможем обменяться контактами."}
	if marker.get("status") in ["WAIT","COOLDOWN"]: return {"ru":"Мы уже обсуждали LINK. Не торопи меня, вернемся к этому позже."}
	var communication=load("res://scripts/identity_communication.gd")
	var frozen: Variant=outgoing.get("_identity_comm_pair")
	if marker.get("status")!="ASK" or not communication.valid_pair(frozen) or frozen!=context.get("_identity_comm_pair") or communication.active_uid(c)!=frozen["human"] or marker.get("recipient")!=Connections.recipient_uid(c,"you") or outgoing.get("delivery")!="READ":
		return {"ru":"Сейчас не могу обменяться контактами."}
	if not _request_epoch_valid(c,frozen,marker): return {"ru":"Эта просьба уже неактуальна. Если хочешь, обсудим LINK позже."}
	var id:=str(frozen["recipient"])
	var uid:=str(frozen["contact"])
	var alias:=slot.begins_with("npc_alt_")
	var last: Variant=relation.get(FACEIT_REQUEST_FIELD,{})
	if not last is Dictionary or last.get("uid")!=uid or last.get("serial")!=outgoing.get("serial") or last.get("recipient")!=marker.get("recipient"):
		return {"ru":"Давай вернемся к этому позже."}
	if last.get("phase") in ["ANSWERED","WITHDRAWN"]: return {"ru":"Этот вопрос уже закрыт."}
	var sent:=int(outgoing.get("minute",-1))
	if sent<0 or now<sent or now-sent>=FACEIT_REQUEST_LIFETIME: return {"ru":"Эта просьба уже неактуальна. Давай вернемся к ней позже."}
	var sender_slot:=str(c.get("faceit_accounts",{}).get("active",""))
	if _link_restricted(c,id,"you") or not Connections.eligible(c,id,slot,uid) or not Connections.eligible(c,"you",sender_slot,str(frozen["human"])): return {"ru":"Не хочу связывать этот аккаунт с личным профилем."}
	var row: Dictionary={}
	if alias:
		row=Connections._alias_row(c,id,slot,uid)
	else:
		for p in c.get("faceit_players",[]):
			if p is Dictionary and p.get("id")==id and primary_uid(p)==uid:
				row=p
				break
	if row.is_empty() or row.is_read_only(): return {"ru":"Сейчас не могу поделиться LINK."}
	if (Connections.npc_alt_visible(c,id,slot,uid,"you") if alias else Connections.npc_visible(c,row,"you")):
		return {"ru":"Да, мой LINK уже доступен. Открой профиль.","link_shared":true}
	var recipient:=str(marker["recipient"])
	var decisions: Variant=row.get("link_disclosure_decisions" if alias else "link_primary_disclosure_decisions",{})
	if not decisions is Dictionary or decisions.get(recipient)==uid or (bool(row.get("link_auto_disclosure_disabled",false)) if alias else row.get("link_primary_auto_disabled_uid")==uid):
		return {"ru":"Я решил не раскрывать этот профиль. Давай оставим общение здесь."}
	var personality: Dictionary=load("res://scripts/npc_chat_personality.gd").traits(id)
	var threshold:=clampi(62-floori((float(personality.get("sociability",50))-50.0)*0.18),54,72)
	if id!=slot: threshold=mini(85,threshold+10)
	var known: bool=slot in s.get("friends",[]) or int(context.get("encounters",0))>=3
	if int(relation.get("tension",0))>=30:
		return {"ru":"После наших разногласий не хочу давать личный контакт. Сначала давай наладим общение."}
	if not known:
		return {"ru":"Мы пока почти не знакомы. Давай сначала пообщаемся или сыграем вместе."}
	if int(relation.get("trust",40))<threshold:
		var refusals: Array=["Пока рано, давай сначала получше познакомимся.","Я не всем даю личный LINK. Давай еще поиграем вместе.","Не хочу пока переносить общение в LINK. Пообщаемся здесь."]
		return {"ru":refusals[posmod((uid+str(outgoing.get("serial"))).hash(),refusals.size())]}
	# No public publication. Grant only to the registered requester, bound to
	# this exact account. A former explicit revocation is never undone here.
	if alias:
		if (row.get("link_private_uid")!=uid or row.get("link_consent_owner")!=id) and not Connections.change_npc_alt(c,id,slot,uid,"CONNECT"): return {"ru":"Сейчас не могу поделиться LINK."}
		if not Connections.share_npc_alt(c,id,slot,uid,"you",true): return {"ru":"Сейчас не могу поделиться LINK."}
	else:
		if row.get("link_faceit_private_uid")!=uid and not Connections.change_npc(c,id,uid,"CONNECT"): return {"ru":"Сейчас не могу поделиться LINK."}
		if not Connections.share_npc(c,id,uid,"you",true): return {"ru":"Сейчас не могу поделиться LINK."}
	return {"ru":"Да, держи мой LINK. Теперь можешь открыть профиль и написать мне там.","link_shared":true}

static func eligible(c: Dictionary, person_id: String, slot: String, uid: String, verification: Variant=null) -> bool:
	return Connections.eligible(c, person_id, slot, uid, verification)

static func own_connected(c: Dictionary, slot: String,verification: Variant=null) -> bool:
	return Connections.own_connected(c, slot, verification)

static func own_has_connection(c: Dictionary) -> bool:
	return Connections.own_has_connection(c)

static func pro_member(c: Dictionary, person_id: String) -> bool:
	return Connections.pro_member(c, person_id)

static func can_disconnect_own(c: Dictionary, slot: String) -> bool:
	return Connections.can_disconnect_own(c, slot)

static func can_transfer_own_account(c: Dictionary, slot: String) -> bool:
	return Connections.can_transfer_own_account(c, slot)

static func can_delete_own_account(c: Dictionary, slot: String) -> bool:
	return Connections.can_delete_own_account(c, slot)

static func public_npc(c: Dictionary, person: Dictionary,verification: Variant=null) -> bool:
	return Connections.public_npc(c, person, verification)

static func change_own(c: Dictionary, slot: String, uid: String, action: String) -> bool:
	return Connections.change_own(c, slot, uid, action)

static func person_fields_visible(c: Dictionary,profile: Dictionary,viewer: String="you",verification: Variant=null) -> bool:
	return Connections.person_fields_visible(c, profile, viewer, verification)

static func visible(c: Dictionary, profile: Dictionary, viewer: String="you",verification: Variant=null) -> bool:
	return Connections.visible(c, profile, viewer, verification)

static func recipient_uid(c: Dictionary, person_id: String) -> String:
	return Connections.recipient_uid(c, person_id)

static func _shared_with(c: Dictionary, row: Dictionary, uid: String, viewer: String) -> bool:
	return Connections._shared_with(c, row, uid, viewer)

static func own_shared(c: Dictionary, slot: String, recipient: String) -> bool:
	return Connections.own_shared(c, slot, recipient)

static func share_own(c: Dictionary, slot: String, uid: String, recipient: String, disclose: bool) -> bool:
	return Connections.share_own(c, slot, uid, recipient, disclose)

static func npc_visible(c: Dictionary, person: Dictionary, viewer: String,verification: Variant=null) -> bool:
	return Connections.npc_visible(c, person, viewer, verification)

static func change_npc(c: Dictionary, id: String, uid: String, action: String) -> bool:
	return Connections.change_npc(c, id, uid, action)

static func share_npc(c: Dictionary,id: String,uid: String,recipient: String,disclose: bool) -> bool:
	return Connections.share_npc(c, id, uid, recipient, disclose)

static func _alias_row(c: Dictionary,id: String,slot: String,uid: String) -> Dictionary:
	return Connections._alias_row(c, id, slot, uid)

static func npc_alt_visible(c: Dictionary,id: String,slot: String,uid: String,viewer: String,verification: Variant=null) -> bool:
	return Connections.npc_alt_visible(c, id, slot, uid, viewer, verification)

static func change_npc_alt(c: Dictionary,id: String,slot: String,uid: String,action: String) -> bool:
	return Connections.change_npc_alt(c, id, slot, uid, action)

static func share_npc_alt(c: Dictionary,id: String,slot: String,uid: String,recipient: String,disclose: bool) -> bool:
	return Connections.share_npc_alt(c, id, slot, uid, recipient, disclose)
