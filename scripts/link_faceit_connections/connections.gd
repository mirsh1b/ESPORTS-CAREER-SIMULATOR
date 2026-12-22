extends "res://scripts/link_faceit_connections/common.gd"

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
