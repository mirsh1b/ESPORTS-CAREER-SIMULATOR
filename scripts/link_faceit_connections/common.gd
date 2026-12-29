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
	return str(person.get("npc_category","")) in ["STREAMER","ATHLETE","PRO","VETERAN","COMPETITIVE","CLUB_COACH","CLUB_SCOUT"] or bool(person.get("streamer_pack",false))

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
	# Visibility needs the verified account ledger, not the three public
	# identifiers for each person. Membership and loan checks are identical.
	var snapshot := Foundation.ownership_snapshot(c)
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

# FACEIT inbox -> LINK: explicit requests use real message delivery and the
# same per-account consent as public/privately shared profile shortcuts.
const FACEIT_REQUEST_TEXT := "Скинешь свой профиль LINK?"
const FACEIT_REQUEST_COOLDOWN := 3 * 1440
const FACEIT_REQUEST_FIELD := "faceit_link_request_v1"
const FACEIT_REQUEST_LEDGER := "faceit_link_request_cooldowns_v2"
const FACEIT_REQUEST_LIFETIME := 2 * 1440
