extends RefCounted

const Identity = preload("res://scripts/identity_link.gd")
const SocialEvents = preload("res://scripts/identity_social_events.gd")
const ProDossier = preload("res://scripts/identity_pro_dossier.gd")
const DISCLOSURE_PENDING := "link_disclosure_pending_v1"
const FACEIT_REQUEST_EPOCHS := "faceit_link_request_epochs_v1"

# A selective grant can enqueue a notice; the notice is not knowledge.
# Human recipients retain the explicit profile acknowledgement.
static func _notice(c: Dictionary,subject: String,slot: String,uid: String,recipient: String,disclose: bool,already_granted: bool) -> void:
	if recipient=="you" or recipient==subject or Identity.uid_for(recipient).is_empty() or c.is_read_only(): return
	var key := JSON.stringify([subject,slot,uid,recipient]).sha256_text()
	var raw: Variant=c.get(DISCLOSURE_PENDING,{})
	if not raw is Dictionary or raw.is_read_only(): return
	if not disclose:
		raw.erase(key)
		if raw.is_empty(): c.erase(DISCLOSURE_PENDING)
		return
	if already_granted: return
	var calendar: Variant=c.get("calendar",{})
	if not calendar is Dictionary: return
	var day: Variant=c.get("day")
	var minute: Variant=calendar.get("minute",480)
	if not (day is int or day is float) or not (minute is int or minute is float): return
	if not is_finite(float(day)) or not is_finite(float(minute)) or float(day)!=floor(float(day)) or float(minute)!=floor(float(minute)) or float(day)<1.0 or float(day)>2147483647.0 or float(minute)<0.0 or float(minute)>=1440.0: return
	raw[key]={"subject":subject,"slot":slot,"uid":uid,"recipient":recipient,"at":(int(day)-1)*1440+int(minute)}
	c[DISCLOSURE_PENDING]=raw

# Invalidate outstanding primary requests when the ownership/consent boundary
# changes, even if the same UID eventually returns from a loan. Only the
# already materialized NPC inbox is touched; no new contacts or world scan.
static func _invalidate_profile_requests(c: Dictionary,subject: String,slot: String,uid: String) -> void:
	if subject=="you" or (not slot.is_empty() and slot!=subject): return
	var root: Variant=c.get("link_private_inbox")
	if not root is Dictionary or root.get("version")!=1 or not root.get("people") is Dictionary: return
	var inbox: Variant=root["people"].get(Identity.uid_for(subject))
	if not inbox is Dictionary or inbox.get("owner_uid")!=Identity.uid_for(subject): return
	var threads: Variant=inbox.get("dm_threads")
	var feed: Variant=inbox.get("dialogue_feed")
	if not threads is Dictionary or not feed is Array: return
	# Feed and thread rows may be separate after JSON reload.
	var ledgers: Array=[feed]
	for rows in threads.values():
		if rows is Array: ledgers.append(rows)
	for ledger in ledgers:
		for row in ledger:
			if not row is Dictionary or row.is_read_only() or row.get("source")!="DIRECT" or not row.has("link_request_uid"): continue
			if not uid.is_empty() and row.get("link_request_uid")!=uid: continue
			# An empty captured UID fails closed when the delayed read arrives.
			row["link_request_uid"]=""

# Requests sent before a transfer, promotion or disconnect must not authorize
# a later connection even if the same account UID comes back. Keep the
# invalidation ledger separate from account payloads and copy it on write.
static func _request_epoch(c: Dictionary) -> int:
	var root: Variant=c.get(FACEIT_REQUEST_EPOCHS,{})
	return int(root.get("serial",0)) if root is Dictionary else 0

static func _invalidate_faceit_requests(c: Dictionary,subject: String,uid: String) -> void:
	var raw: Variant=c.get(FACEIT_REQUEST_EPOCHS,{})
	var root: Dictionary=raw.duplicate() if raw is Dictionary else {}
	var old: Variant=root.get("keys",{})
	var keys: Dictionary=old.duplicate() if old is Dictionary else {}
	var day:=int(c.get("day",1))
	var serial:=_request_epoch(c)+1
	# Older invalidations cannot affect an unexpired two-day request.
	for key in keys.keys():
		var entry: Variant=keys[key]
		if not entry is Dictionary or int(entry.get("day",day))<day-3: keys.erase(key)
	var key: String=("person:"+subject) if uid.is_empty() else ("account:"+uid)
	keys[key]={"serial":serial,"day":day}
	root["serial"]=serial
	root["keys"]=keys
	c[FACEIT_REQUEST_EPOCHS]=root

static func _request_epoch_valid(c: Dictionary,frozen: Dictionary,marker: Dictionary) -> bool:
	var stamp: Variant=marker.get("epoch",0)
	if not (stamp is int or stamp is float) or not is_finite(float(stamp)) or float(stamp)<0 or float(stamp)!=floor(float(stamp)) or float(stamp)>float(_request_epoch(c)): return false
	var root: Variant=c.get(FACEIT_REQUEST_EPOCHS,{})
	if not root is Dictionary or not root.get("keys",{}) is Dictionary: return false
	var keys: Dictionary=root.get("keys",{})
	for key in ["account:"+str(frozen["human"]),"account:"+str(frozen["contact"]),"person:you","person:"+str(frozen["recipient"])]:
		var row: Variant=keys.get(key,{})
		if not row is Dictionary or int(row.get("serial",0))>int(stamp): return false
	return true

# Copy-on-write: account deletion can operate on a shallow staged career.
# Do not mutate the live queue before its SaveManager transaction commits.
# NPC transfer transactions already deep-copy their career.
static func cancel_pending(c: Dictionary,subject: String,slot: String="",uid: String="") -> void:
	if c.is_read_only() or Identity.uid_for(subject).is_empty(): return
	_invalidate_faceit_requests(c,subject,uid)
	_invalidate_profile_requests(c,subject,slot,uid)
	var raw: Variant=c.get(DISCLOSURE_PENDING)
	if not raw is Dictionary: return
	var remaining: Dictionary=raw.duplicate()
	for key in raw:
		var row: Variant=raw[key]
		if not row is Dictionary or row.get("subject")!=subject: continue
		if not slot.is_empty() and row.get("slot")!=slot: continue
		if not uid.is_empty() and row.get("uid")!=uid: continue
		remaining.erase(key)
	if remaining.size()==raw.size(): return
	if remaining.is_empty(): c.erase(DISCLOSURE_PENDING)
	else: c[DISCLOSURE_PENDING]=remaining

static func _has_grant(row: Dictionary,uid: String,recipient: String) -> bool:
	var grants: Variant=row.get("link_disclosure",{})
	return grants is Dictionary and grants.get(recipient)==uid

# A public connection belongs to a specific FACEIT account, not its holder.
static func primary_uid(person: Dictionary) -> String:
	return str(person.get("faceit_account_uid","faceit_primary_"+str(person.get("id",""))))

# Recruitment is about a real, usable primary account and a physical person.
# Public/private LINK consent is not a sporting qualification. The accepted
# professional contract supplies the team-specific publication policy.
static func npc_pro_linkable(person: Dictionary) -> bool:
	var id := str(person.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return false
	if person.has("retired_day") or bool(person.get("retired",false)): return false
	if bool(person.get("locked",false)) or bool(person.get("darknet_contract",false)) or bool(person.get("faceit_no_account",false)): return false
	var uid := primary_uid(person)
	return not uid.is_empty() and uid==uid.strip_edges() and not Identity.npc_identity(person,id).is_empty()

# Public-facing NPCs use their real in-world identity and one public primary.
static func public_identity(person: Dictionary) -> bool:
	var id := str(person.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return false
	return str(person.get("npc_category","")) in ["STREAMER","ATHLETE","PRO","VETERAN","COMPETITIVE"] or bool(person.get("streamer_pack",false))

static func _publish_public_binding(person: Dictionary,uid: String) -> void:
	person["link_faceit_private_uid"]=uid
	person["link_faceit_public_uid"]=uid
	person.erase("link_primary_auto_disabled_uid")
	person.erase("link_faceit_team_auto_uid")
	person.erase("link_faceit_team_auto_private_uid")

static func _publish_team_binding(person: Dictionary,uid: String) -> void:
	person.erase("link_primary_auto_disabled_uid")
	if bool(person.get("account_buyer",false)) and person.get("link_faceit_private_uid")!=uid:
		person["link_faceit_private_uid"]=uid
		person["link_faceit_team_auto_private_uid"]=uid
	if person.get("link_faceit_public_uid")==uid: return
	person["link_faceit_public_uid"]=uid
	person["link_faceit_team_auto_uid"]=uid

static func initialize_npc(person: Dictionary, force_pro_team: bool = false) -> void:
	if not Identity.initialize_npc(person) or person.is_read_only() or not npc_pro_linkable(person): return
	var life: Dictionary=person.get("career_life",{}) if person.get("career_life",{}) is Dictionary else {}
	var permanent := public_identity(person)
	var pro_team := permanent or force_pro_team or not str(life.get("club","")).is_empty()
	var uid := primary_uid(person)
	if not pro_team:
		if not person.has("link_faceit_public_uid"): person["link_faceit_public_uid"]=""
		return
	# Legacy initialization has no ownership ledger. Replaced accounts and
	# stale bindings are repaired only by sync_pro_connections after verification.
	var private_uid := str(person.get("link_faceit_private_uid",""))
	var public_uid := str(person.get("link_faceit_public_uid",""))
	if not private_uid.is_empty() and private_uid!=uid: return
	if not public_uid.is_empty() and public_uid!=uid: return
	if bool(person.get("account_buyer",false)) and private_uid!=uid: return
	if permanent: _publish_public_binding(person,uid)
	else: _publish_team_binding(person,uid)

static func release_team_auto_binding(person: Dictionary) -> void:
	if person.is_read_only() or public_identity(person): return
	var uid := str(person.get("link_faceit_team_auto_uid",""))
	if not uid.is_empty() and person.get("link_faceit_public_uid","")==uid:
		person["link_faceit_public_uid"]=""
	person.erase("link_faceit_team_auto_uid")
	var private_uid := str(person.get("link_faceit_team_auto_private_uid",""))
	var grants: Variant=person.get("link_disclosure",{})
	if not private_uid.is_empty() and person.get("link_faceit_private_uid")==private_uid and person.get("link_faceit_public_uid")!=private_uid and grants is Dictionary and not grants.values().has(private_uid):
		person.erase("link_faceit_private_uid")
	person.erase("link_faceit_team_auto_private_uid")

# The actual market roster, including reserves and temporarily injured
# members, wins over stale career_life.club mirrors. Old saves may not yet
# have the market ledger, so retain their legacy membership until normalized.
static func roster_ids(c: Dictionary) -> Dictionary:
	var out := {}
	var market: Variant=c.get("club_market",{})
	var clubs: Variant=market.get("clubs",{}) if market is Dictionary else {}
	if clubs is Dictionary and not clubs.is_empty():
		for club in clubs.values():
			if not club is Dictionary or not club.get("roster",[]) is Array: continue
			for deal in club.get("roster",[]):
				var id := str(deal.get("id","")) if deal is Dictionary else str(deal)
				if not id.is_empty() and id!="you": out[id]=true
		return out
	for person in c.get("faceit_players",[]):
		if not person is Dictionary: continue
		var life: Variant=person.get("career_life",{})
		if life is Dictionary and not str(life.get("club","")).is_empty():
			var id := str(person.get("id",""))
			if not id.is_empty() and id!="you": out[id]=true
	return out

# Repair only verified current ownership. Do not copy consent from a sold or
# loaned account, grant personal friendship, or reveal alternate identities.
static func sync_pro_connections(c: Dictionary) -> void:
	if c.is_read_only(): return
	var members := roster_ids(c)
	var snapshot := _verified_snapshot(c)
	for person in c.get("faceit_players",[]):
		if not person is Dictionary or person.is_read_only(): continue
		var id := str(person.get("id",""))
		var permanent := public_identity(person)
		if not members.has(id) and not permanent:
			release_team_auto_binding(person)
			continue
		if not Identity.initialize_npc(person) or not npc_pro_linkable(person): continue
		var uid := primary_uid(person)
		if not _owns_slot(snapshot,id,id,uid): continue
		var stale := {}
		for key in ["link_faceit_public_uid","link_faceit_private_uid","link_faceit_team_auto_uid","link_faceit_team_auto_private_uid"]:
			var previous := str(person.get(key,""))
			if not previous.is_empty() and previous!=uid:
				stale[previous]=true
				person.erase(key)
		for previous in stale: cancel_pending(c,id,id,str(previous))
		# Keep explicit grants/decisions for the current UID only.
		for key in ["link_disclosure","link_primary_disclosure_decisions"]:
			var raw: Variant=person.get(key,{})
			if raw is Dictionary:
				var retained: Dictionary={}
				for target in raw:
					if raw[target]==uid: retained[target]=uid
				if retained.is_empty(): person.erase(key)
				else: person[key]=retained
		if permanent: _publish_public_binding(person,uid)
		else: _publish_team_binding(person,uid)

static func npc_connected(person: Dictionary) -> bool:
	var id := str(person.get("id",""))
	if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return false
	if bool(person.get("faceit_no_account",false)) or bool(person.get("locked",false)) or bool(person.get("darknet_contract",false)): return false
	var uid := primary_uid(person)
	# Legacy adoption never covers purchased accounts. Explicit new consent can.
	if bool(person.get("account_buyer",false)) and person.get("link_faceit_private_uid")!=uid: return false
	return not uid.is_empty() and person.get("link_faceit_public_uid","")==uid

static func own_public(account: Dictionary) -> bool:
	if bool(account.get("locked",false)) or bool(account.get("darknet_contract",false)): return false
	var uid := str(account.get("account_uid",""))
	return not uid.is_empty() and account.get("link_private_uid","")==uid and account.get("link_public_uid","")==uid


# Read-only permission boundary for current account ownership. The caller must
# normalize the career first. Never infer ownership from a nickname or friendship.
const Foundation = preload("res://scripts/identity_foundation.gd")

# For one synchronous UI build only; never retain it across transfers, loans or ticks.
static func visibility_snapshot(c: Dictionary) -> Dictionary:
	return _verified_snapshot(c)

static func _verified_snapshot(c: Dictionary) -> Dictionary:
	# The foundation snapshot tolerates malformed containers for diagnostics.
	# Verification must instead fail closed on uncertain loan evidence.
	var service: Variant=c.get("darknet_service",{})
	if not service is Dictionary: return {}
	var active: Variant=service.get("active",{})
	var workers: Variant=service.get("npc_active",{})
	if not active is Dictionary or not workers is Dictionary: return {}
	for contract in workers.values():
		if not contract is Dictionary: return {}
	var snapshot := Foundation.snapshot(c)
	return snapshot if snapshot["issues"].is_empty() else {}

static func _owns_slot(snapshot: Dictionary,person_id: String,slot: String,uid: String) -> bool:
	if snapshot.is_empty() or uid.is_empty() or uid!=uid.strip_edges() or person_id.is_empty() or slot.is_empty() or snapshot["conflicts"].has(uid): return false
	var entry: Dictionary=snapshot["accounts"].get(uid,{})
	return entry.get("owner_id")==person_id and entry.get("holder_id")==person_id and entry.get("slot")==slot and not bool(entry.get("loan",false))

# The verified ownership snapshot already rejects duplicate active person IDs.
# In that scope the permanent catalog slot can safely bypass the linear search.
# Generation successors and reordered/legacy rosters still use exact live IDs.
static func _verified_person(c: Dictionary,id: String) -> Dictionary:
	var players: Variant=c.get("faceit_players",[])
	if not players is Array: return {}
	var number := id.trim_prefix("npc_")
	if id.begins_with("npc_") and number.is_valid_int():
		var slot := int(number)
		if slot>=900000: slot=1000+slot-900000
		if slot>=0 and slot<players.size():
			var row: Variant=players[slot]
			if row is Dictionary and row.get("id")==id: return row
	for row in players:
		if row is Dictionary and row.get("id")==id: return row
	return {}

static func eligible(c: Dictionary, person_id: String, slot: String, uid: String, verification: Variant=null) -> bool:
	if uid.is_empty() or uid!=uid.strip_edges() or person_id.is_empty() or slot.is_empty(): return false
	var snapshot: Dictionary=verification if verification is Dictionary else _verified_snapshot(c)
	if not _owns_slot(snapshot,person_id,slot,uid): return false
	var inventory: Dictionary=c.get("faceit_accounts",{})
	if person_id=="you":
		var account: Variant=inventory.get("own",{}).get(slot)
		return account is Dictionary and account.get("account_uid")==uid and account.get("owner")=="you" and not bool(account.get("locked",false)) and not bool(account.get("darknet_contract",false))
	if slot!=person_id:
		var alias := _alias_row(c,person_id,slot,uid)
		return not alias.is_empty() and not recipient_uid(c,person_id).is_empty() and not bool(alias.get("locked",false)) and not bool(alias.get("darknet_contract",false)) and not alias.has("retired_day") and not bool(alias.get("retired",false))
	var raw := _verified_person(c,person_id)
	return not raw.is_empty() and not raw.has("retired_day") and not bool(raw.get("retired",false)) and not bool(raw.get("locked",false)) and not bool(raw.get("darknet_contract",false)) and not bool(raw.get("faceit_no_account",false)) and primary_uid(raw)==uid and not Identity.npc_identity(raw).is_empty()

static func own_connected(c: Dictionary, slot: String,verification: Variant=null) -> bool:
	var account: Variant=c.get("faceit_accounts",{}).get("own",{}).get(slot)
	if not account is Dictionary: return false
	var uid: Variant=account.get("account_uid")
	return uid is String and account.get("link_private_uid")==uid and not Identity.player_author(c.get("link_channels",{})).is_empty() and eligible(c,"you",slot,uid,verification)

static func own_has_connection(c: Dictionary) -> bool:
	var own: Variant=c.get("faceit_accounts",{}).get("own",{})
	if not own is Dictionary: return false
	for slot in own:
		if own_connected(c,str(slot)): return true
	return false

static func pro_member(c: Dictionary, person_id: String) -> bool:
	if person_id!="you": return roster_ids(c).has(person_id)
	var status := str(ProDossier.membership(c,person_id).get("status",""))
	if status in ["ACTIVE","CONFLICT"]: return true
	if person_id=="you":
		# An accepted amateur-to-pro promotion is already a binding commitment:
		# keep at least one LINK-connected FACEIT account until the transfer lands.
		var promotion_state: Variant=c.get("team_promotion",{})
		if promotion_state is Dictionary:
			var promotion_offer: Variant=promotion_state.get("offer",{})
			if promotion_offer is Dictionary and promotion_offer.get("status","")=="ACCEPTED":
				var promotion_team: Variant=promotion_offer.get("team",{})
				if promotion_team is Dictionary and str(promotion_team.get("key",""))=="player":
					return true
		var deal: Variant=c.get("pro_career",{}).get("contract",{})
		if not deal is Dictionary: return false
		var day := int(c.get("day",1))
		return not str(deal.get("tag","")).is_empty() and int(deal.get("start",day))<=day and day<int(deal.get("end",0))
	return false

# While a professional contract is active, at least one FACEIT account must
# remain connected to LINK. Other linked accounts can still be removed.
static func can_disconnect_own(c: Dictionary, slot: String) -> bool:
	if not pro_member(c,"you"): return true
	var own: Variant=c.get("faceit_accounts",{}).get("own",{})
	if not own is Dictionary: return false
	for other_slot in own:
		if str(other_slot)!=slot and own_connected(c,str(other_slot)): return true
	return false

static func can_transfer_own_account(c: Dictionary, slot: String) -> bool:
	if not pro_member(c,"you"): return true
	# A transfer may remove the current account from the owner's inventory.
	# Require another valid LINK connection to survive the transfer.
	if not own_has_connection(c): return false
	if own_connected(c,slot): return can_disconnect_own(c,slot)
	return true

static func can_delete_own_account(c: Dictionary, slot: String) -> bool:
	if not pro_member(c,"you"): return true
	var own: Variant=c.get("faceit_accounts",{}).get("own",{})
	if not own is Dictionary or not own.has(slot) or own.size()<=1: return false
	if own_connected(c,slot): return can_disconnect_own(c,slot)
	return true

static func _current_npc(c: Dictionary, person: Dictionary,verification: Variant=null) -> Dictionary:
	var id := str(person.get("id",""))
	if id=="you" or id.begins_with("npc_alt_") or bool(person.get("is_alias",false)): return {}
	if verification is Dictionary and not verification.is_empty():
		var row := _verified_person(c,id)
		return row if not row.is_empty() and primary_uid(row)==primary_uid(person) else {}
	for raw in c.get("faceit_players",[]):
		if raw is Dictionary and raw.get("id")==id and primary_uid(raw)==primary_uid(person): return raw
	return {}

static func public_npc(c: Dictionary, person: Dictionary,verification: Variant=null) -> bool:
	var current := _current_npc(c,person,verification)
	var id := str(current.get("id",""))
	return npc_connected(current) and eligible(c,id,id,primary_uid(current),verification)

static func change_own(c: Dictionary, slot: String, uid: String, action: String) -> bool:
	var state: Dictionary=c.get("faceit_accounts",{})
	var account: Variant=state.get("own",{}).get(slot)
	if not account is Dictionary or account.is_read_only() or uid.is_empty() or account.get("account_uid")!=uid or account.get("owner")!="you": return false
	# Keep one linked account for the full duration of a professional contract.
	if action=="DISCONNECT":
		if not can_disconnect_own(c,slot): return false
		account.erase("link_private_uid")
		account.erase("link_public_uid")
		account.erase("link_disclosure")
		cancel_pending(c,"you",slot,uid)
		return true
	if action=="HIDE":
		account.erase("link_public_uid")
		return true
	if action not in ["CONNECT","PUBLISH"] or state.get("active")!=slot or not bool(state.get("signed_in",false)) or Identity.player_author(c.get("link_channels",{})).is_empty() or not eligible(c,"you",slot,uid): return false
	if action=="CONNECT":
		account["link_private_uid"]=uid
		# Connecting never implicitly publishes an old or malformed marker.
		account.erase("link_public_uid")
		account.erase("link_disclosure")
		cancel_pending(c,"you",slot,uid)
		return true
	if account.get("link_private_uid")!=uid: return false
	account["link_public_uid"]=uid
	return true

# Presentation gate for physical-person data on an account surface. Avoid
# building the full ownership snapshot for the common undisclosed case.
# Alternate accounts remain account-only even when a LINK shortcut exists.
static func person_fields_visible(c: Dictionary,profile: Dictionary,viewer: String="you",verification: Variant=null) -> bool:
	var id := str(profile.get("id",""))
	if id=="you": return viewer=="you"
	if id.is_empty() or id.begins_with("npc_alt_") or bool(profile.get("is_alias",false)): return false
	var uid := primary_uid(profile)
	if not npc_connected(profile) and (profile.get("link_faceit_private_uid")!=uid or not _shared_with(c,profile,uid,viewer)): return false
	return npc_visible(c,profile,viewer,verification)

# A viewer can see a public link, not the account's private verification.
# This is a disclosure of one current account, not other aliases or owner history.
static func visible(c: Dictionary, profile: Dictionary, viewer: String="you",verification: Variant=null) -> bool:
	var id := str(profile.get("id",""))
	if id=="you":
		var state: Dictionary=c.get("faceit_accounts",{})
		var slot := str(state.get("active",""))
		var account: Variant=state.get("own",{}).get(slot)
		if not account is Dictionary or not own_connected(c,slot,verification): return false
		return viewer=="you" or own_public(account) or _shared_with(c,account,str(account["account_uid"]),viewer)
	return npc_visible(c,profile,viewer,verification)


# Grants are consent for one stable FACEIT UID and one registered LINK UID.
# They are not friendship, proof of acquaintance, or persistent knowledge.
static func recipient_uid(c: Dictionary, person_id: String) -> String:
	if person_id=="you": return str(Identity.player_author(c.get("link_channels",{})).get("link_uid",""))
	for raw in c.get("faceit_players",[]):
		if raw is Dictionary and raw.get("id")==person_id:
			return str(Identity.npc_author(person_id,raw).get("link_uid",""))
	return ""

static func _shared_with(c: Dictionary, row: Dictionary, uid: String, viewer: String) -> bool:
	var recipient := recipient_uid(c,viewer)
	var grants: Variant=row.get("link_disclosure",{})
	return not recipient.is_empty() and grants is Dictionary and grants.get(recipient)==uid

static func _set_grant(row: Dictionary, uid: String, recipient: String, disclose: bool) -> bool:
	if recipient.is_empty(): return false
	var grants: Variant=row.get("link_disclosure",{})
	if not grants is Dictionary:
		if not disclose: return false
		grants={}
	if grants.is_read_only(): return false
	if disclose: grants[recipient]=uid
	else: grants.erase(recipient)
	row["link_disclosure"]=grants
	return true

static func own_shared(c: Dictionary, slot: String, recipient: String) -> bool:
	if not own_connected(c,slot): return false
	var row: Dictionary=c["faceit_accounts"]["own"][slot]
	return _shared_with(c,row,str(row["account_uid"]),recipient)

static func share_own(c: Dictionary, slot: String, uid: String, recipient: String, disclose: bool) -> bool:
	if recipient=="you": return false
	var state: Dictionary=c.get("faceit_accounts",{})
	var row: Variant=state.get("own",{}).get(slot)
	if not row is Dictionary or row.is_read_only() or row.get("owner")!="you" or row.get("account_uid")!=uid: return false
	if disclose and (state.get("active")!=slot or not bool(state.get("signed_in",false)) or not own_connected(c,slot)): return false
	var target := recipient_uid(c,recipient) if disclose else Identity.uid_for(recipient)
	var already := _has_grant(row,uid,target)
	if not _set_grant(row,uid,target,disclose): return false
	_notice(c,"you",slot,uid,recipient,disclose,already)
	return true

# NPC primary accounts use the same current-owner and recipient checks.
# Legacy public adoption is preserved; explicit NPC consent is a separate
# action for future social decisions, not a new random disclosure roll.
static func npc_visible(c: Dictionary, person: Dictionary, viewer: String,verification: Variant=null) -> bool:
	var current := _current_npc(c,person,verification)
	var id := str(current.get("id",""))
	var uid := primary_uid(current)
	# Negative consent does not require rebuilding the entire ownership ledger.
	# Every positive visibility decision still passes the same ownership gate.
	var disclosed: bool=npc_connected(current) or (not uid.is_empty() and current.get("link_faceit_private_uid")==uid and (viewer==id or _shared_with(c,current,uid,viewer)))
	return disclosed and eligible(c,id,id,uid,verification)

static func change_npc(c: Dictionary, id: String, uid: String, action: String) -> bool:
	for raw in c.get("faceit_players",[]):
		if not raw is Dictionary or raw.get("id")!=id or primary_uid(raw)!=uid: continue
		if raw.is_read_only(): return false
		var signed := pro_member(c,id) or public_identity(raw)
		if signed and action in ["DISCONNECT","HIDE"]: return false
		if action=="DISCONNECT":
			raw.erase("link_reconnect_auto_uid")
			raw["link_faceit_public_uid"]=""
			raw.erase("link_faceit_team_auto_uid")
			raw.erase("link_faceit_team_auto_private_uid")
			raw.erase("link_faceit_private_uid")
			raw.erase("link_disclosure")
			raw["link_primary_auto_disabled_uid"]=uid
			cancel_pending(c,id,id,uid)
			return true
		if action=="HIDE":
			raw.erase("link_reconnect_auto_uid")
			if npc_connected(raw): raw["link_faceit_private_uid"]=uid
			raw["link_faceit_public_uid"]=""
			raw.erase("link_faceit_team_auto_uid")
			return true
		if action not in ["CONNECT","PUBLISH"] or not eligible(c,id,id,uid): return false
		if action=="CONNECT":
			if signed:
				# Connecting a signed player cannot hide the mandatory team link.
				if public_identity(raw): _publish_public_binding(raw,uid)
				else: _publish_team_binding(raw,uid)
				return true
			raw.erase("link_reconnect_auto_uid")
			raw["link_faceit_private_uid"]=uid
			raw["link_faceit_public_uid"]=""
			raw.erase("link_faceit_team_auto_uid")
			raw.erase("link_faceit_team_auto_private_uid")
			raw.erase("link_primary_auto_disabled_uid")
			raw.erase("link_disclosure")
			cancel_pending(c,id,id,uid)
			return true
		if raw.get("link_faceit_private_uid")!=uid: return false
		raw["link_faceit_public_uid"]=uid
		raw.erase("link_faceit_team_auto_uid")
		raw.erase("link_faceit_team_auto_private_uid")
		raw.erase("link_primary_auto_disabled_uid")
		return true
	var slot := _alias_slot_by_uid(c,id,uid)
	return not slot.is_empty() and change_npc_alt(c,id,slot,uid,action)

static func share_npc(c: Dictionary,id: String,uid: String,recipient: String,disclose: bool) -> bool:
	if id==recipient: return false
	for raw in c.get("faceit_players",[]):
		if not raw is Dictionary or raw.get("id")!=id or primary_uid(raw)!=uid: continue
		if raw.is_read_only(): return false
		var target := recipient_uid(c,recipient) if disclose else Identity.uid_for(recipient)
		if target.is_empty(): return false
		if disclose and (not eligible(c,id,id,uid) or (raw.get("link_faceit_private_uid")!=uid and not npc_connected(raw))): return false
		var already := _has_grant(raw,uid,target)
		if not _set_grant(raw,uid,target,disclose): return false
		if disclose:
			raw["link_faceit_private_uid"]=uid
			raw.erase("link_faceit_team_auto_private_uid")
		_notice(c,id,id,uid,recipient,disclose,already)
		var decisions: Variant=raw.get("link_primary_disclosure_decisions",{})
		decisions=decisions.duplicate() if decisions is Dictionary else {}
		decisions[target]=uid
		raw["link_primary_disclosure_decisions"]=decisions
		return true
	var slot := _alias_slot_by_uid(c,id,uid)
	return not slot.is_empty() and share_npc_alt(c,id,slot,uid,recipient,disclose)

# Existing UID-based NPC APIs also resolve alternate accounts without guessing.
# Ambiguous matching rows cannot select an arbitrary slot.
static func _alias_slot_by_uid(c: Dictionary,id: String,uid: String) -> String:
	var state: Variant=c.get("faceit_accounts",{})
	if not state is Dictionary or not state.get("npc") is Dictionary: return ""
	var slot := ""
	for key in state["npc"]:
		if _alias_row(c,id,str(key),uid).is_empty(): continue
		if not slot.is_empty(): return ""
		slot=str(key)
	return slot

# Alternate accounts keep consent on the exact inventory row, never on a
# physical person's primary account or a projected public alias profile.
static func _alias_row(c: Dictionary,id: String,slot: String,uid: String) -> Dictionary:
	if id=="you" or Identity.uid_for(id).is_empty() or not slot.begins_with("npc_alt_") or uid.is_empty(): return {}
	var state: Variant=c.get("faceit_accounts",{})
	if not state is Dictionary or not state.get("npc") is Dictionary: return {}
	var row: Variant=state["npc"].get(slot)
	if not row is Dictionary or row.get("owner")!=id or row.get("id")!=slot or row.get("account_uid",slot)!=uid: return {}
	return row

static func npc_alt_visible(c: Dictionary,id: String,slot: String,uid: String,viewer: String,verification: Variant=null) -> bool:
	var row := _alias_row(c,id,slot,uid)
	if row.is_empty() or row.get("link_consent_owner")!=id or row.get("link_private_uid")!=uid: return false
	if not (viewer==id or row.get("link_public_uid")==uid or _shared_with(c,row,uid,viewer)): return false
	return eligible(c,id,slot,uid,verification)

static func change_npc_alt(c: Dictionary,id: String,slot: String,uid: String,action: String) -> bool:
	var row := _alias_row(c,id,slot,uid)
	if row.is_empty() or row.is_read_only(): return false
	if action=="DISCONNECT":
		row.erase("link_private_uid")
		row.erase("link_public_uid")
		row.erase("link_disclosure")
		row.erase("link_consent_owner")
		# Explicit disconnect is a durable decision, even with no previous recipients.
		row["link_auto_disclosure_disabled"]=true
		cancel_pending(c,id,slot,uid)
		return true
	if action=="HIDE":
		row.erase("link_public_uid")
		return true
	if action not in ["CONNECT","PUBLISH"] or not eligible(c,id,slot,uid): return false
	if action=="CONNECT":
		row["link_consent_owner"]=id
		row["link_private_uid"]=uid
		row.erase("link_public_uid")
		row.erase("link_disclosure")
		cancel_pending(c,id,slot,uid)
		return true
	if row.get("link_private_uid")!=uid or row.get("link_consent_owner")!=id: return false
	row["link_public_uid"]=uid
	return true

static func share_npc_alt(c: Dictionary,id: String,slot: String,uid: String,recipient: String,disclose: bool) -> bool:
	if id==recipient: return false
	var row := _alias_row(c,id,slot,uid)
	if row.is_empty() or row.is_read_only(): return false
	var target := recipient_uid(c,recipient) if disclose else Identity.uid_for(recipient)
	if target.is_empty(): return false
	if disclose and (row.get("link_private_uid")!=uid or row.get("link_consent_owner")!=id or not eligible(c,id,slot,uid)): return false
	var already := _has_grant(row,uid,target)
	if not _set_grant(row,uid,target,disclose): return false
	_notice(c,id,slot,uid,recipient,disclose,already)
	# A later autonomous decision must not undo an explicit revocation.
	var decisions: Variant=row.get("link_disclosure_decisions",{})
	decisions=decisions.duplicate() if decisions is Dictionary else {}
	decisions[target]=uid
	row["link_disclosure_decisions"]=decisions
	return true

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
	var target := recipient_uid(c,friend)
	if target.is_empty(): return
	var raw: Variant=c.get("faceit_accounts",{}).get("npc",{}).get(slot)
	if not raw is Dictionary: return
	var uid := str(raw.get("account_uid",slot))
	if not _played_with_friend(lobby,id,slot,uid,friend): return
	var row := _alias_row(c,id,slot,uid)
	if row.is_empty() or row.is_read_only() or bool(row.get("link_auto_disclosure_disabled",false)): return
	var decisions: Variant=row.get("link_disclosure_decisions",{})
	if not decisions is Dictionary or decisions.has(target): return
	if not eligible(c,id,slot,uid): return
	# Respect a previous disconnect even for a different friend.
	if not row.has("link_private_uid"):
		if not decisions.is_empty() or not change_npc_alt(c,id,slot,uid,"CONNECT"): return
	share_npc_alt(c,id,slot,uid,friend,true)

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
	return id if npc_alt_visible(c,id,slot,uid,viewer) else ""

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
		if not (viewer==id or row.get("link_public_uid")==uid or _shared_with(c,row,uid,viewer)): continue
		if not verification is Dictionary: verification=_verified_snapshot(c)
		if not npc_alt_visible(c,id,slot,uid,viewer,verification): continue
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
	var recipient := recipient_uid(c,peer)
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
		if not eligible(c,id,id,uid): return false
		if p.get("link_faceit_private_uid")!=uid:
			# Never override a previous explicit hide/disconnect or replace
			# the consent of another account.
			if not str(p.get("link_faceit_private_uid","")).is_empty(): return false
			if not decisions.is_empty() or not change_npc(c,id,uid,"CONNECT"): return false
		elif p.get("link_reconnect_auto_uid")!=uid:
			# Manually connected or hidden accounts stay private unless
			# the owner makes an explicit disclosure.
			return false
		if not share_npc(c,id,uid,peer,true): return false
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
		return uid if eligible(c,id,id,uid) else ""
	return ""

# An actual addressed, read LINK request, not a random daily reveal. The inbox
# validates paired message copies and the delivery-time account UID.
static func consider_primary_request(c: Dictionary,id: String,peer: String,raw: String,day: int,expected_uid: String="") -> bool:
	if id=="you" or id==peer or day<1 or expected_uid.is_empty() or not is_primary_request(raw) or _link_restricted(c,id,peer): return false
	var recipient := recipient_uid(c,peer)
	if recipient.is_empty(): return false
	for p in c.get("faceit_players",[]):
		if not p is Dictionary or p.get("id")!=id or p.is_read_only(): continue
		if not _trusted_link_peer(c,id,peer,day): return false
		var uid := primary_uid(p)
		if uid!=expected_uid or p.get("link_primary_auto_disabled_uid")==uid or not eligible(c,id,id,uid): return false
		var decisions: Variant=p.get("link_primary_disclosure_decisions",{})
		if not decisions is Dictionary or decisions.get(recipient)==uid: return false
		if npc_connected(p): return false
		if p.get("link_faceit_private_uid")!=uid:
			if not change_npc(c,id,uid,"CONNECT"): return false
		return share_npc(c,id,uid,peer,true)
	return false

# Consent is current access, not an archive fact or transferable account asset.
static func strip_account_consent(row: Dictionary) -> void:
	for key in ["link_private_uid","link_public_uid","link_disclosure","link_consent_owner","link_disclosure_decisions","link_auto_disclosure_disabled","link_faceit_private_uid","link_faceit_public_uid","link_faceit_team_auto_uid","link_faceit_team_auto_private_uid","link_primary_disclosure_decisions","link_primary_auto_disabled_uid"]:
		row.erase(key)


# FACEIT inbox -> LINK: explicit requests use real message delivery and the
# same per-account consent as public/privately shared profile shortcuts.
const FACEIT_REQUEST_TEXT := "Скинешь свой профиль LINK?"
const FACEIT_REQUEST_COOLDOWN := 3 * 1440
const FACEIT_REQUEST_FIELD := "faceit_link_request_v1"
const FACEIT_REQUEST_LEDGER := "faceit_link_request_cooldowns_v2"
const FACEIT_REQUEST_LIFETIME := 2 * 1440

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
	return visible(c,profile)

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
	var recipient:=recipient_uid(c,"you")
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
	var recipient:=recipient_uid(c,"you")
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
	if marker.get("status")!="ASK" or not communication.valid_pair(frozen) or frozen!=context.get("_identity_comm_pair") or communication.active_uid(c)!=frozen["human"] or marker.get("recipient")!=recipient_uid(c,"you") or outgoing.get("delivery")!="READ":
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
	if _link_restricted(c,id,"you") or not eligible(c,id,slot,uid) or not eligible(c,"you",sender_slot,str(frozen["human"])): return {"ru":"Не хочу связывать этот аккаунт с личным профилем."}
	var row: Dictionary={}
	if alias:
		row=_alias_row(c,id,slot,uid)
	else:
		for p in c.get("faceit_players",[]):
			if p is Dictionary and p.get("id")==id and primary_uid(p)==uid:
				row=p
				break
	if row.is_empty() or row.is_read_only(): return {"ru":"Сейчас не могу поделиться LINK."}
	if (npc_alt_visible(c,id,slot,uid,"you") if alias else npc_visible(c,row,"you")):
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
		if (row.get("link_private_uid")!=uid or row.get("link_consent_owner")!=id) and not change_npc_alt(c,id,slot,uid,"CONNECT"): return {"ru":"Сейчас не могу поделиться LINK."}
		if not share_npc_alt(c,id,slot,uid,"you",true): return {"ru":"Сейчас не могу поделиться LINK."}
	else:
		if row.get("link_faceit_private_uid")!=uid and not change_npc(c,id,uid,"CONNECT"): return {"ru":"Сейчас не могу поделиться LINK."}
		if not share_npc(c,id,uid,"you",true): return {"ru":"Сейчас не могу поделиться LINK."}
	return {"ru":"Да, держи мой LINK. Теперь можешь открыть профиль и написать мне там.","link_shared":true}
