extends RefCounted

# Internal match-time evidence, never a public profile or NPC knowledge source.
# Reads only selected profiles and normalized inventory, not the entire roster.
const KEY := "_identity_at_start"
const ChatPersonality = preload("res://scripts/npc_chat_personality.gd")
const ChatDelivery = preload("res://scripts/faceit_match_chat_delivery.gd")
const ChatPersona = preload("res://scripts/faceit_match_chat_personas.gd")
const ChatSpeech = preload("res://scripts/faceit_match_chat_speech.gd")
const AdvancedVoice = preload("res://scripts/faceit_match_chat_public_voices.gd")
const PressureVoice = preload("res://scripts/faceit_match_chat_pressure_voice.gd")
const SocialVoice = preload("res://scripts/faceit_match_chat_social_voice.gd")
const CatalogVoice = preload("res://scripts/faceit_match_chat_catalog_voice.gd")
const Conversation = preload("res://scripts/match_conversation.gd")
const MatchVoice = preload("res://scripts/match_voice.gd")
const StreamerCatalog = preload("res://scripts/russian_streamers.gd")
const ReferenceNames = preload("res://scripts/npc_nicknames.gd")

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _id(value: Variant) -> String:
	return value if value is String and not value.is_empty() and value==value.strip_edges() else ""

static func _alias_operator(slot: String) -> String:
	var parts := slot.split("_")
	return "npc_"+parts[2] if parts.size()==4 and parts[0]=="npc" and parts[1]=="alt" and not parts[2].is_empty() and not parts[3].is_empty() else ""

static func capture(c: Dictionary, profile: Dictionary) -> Dictionary:
	var id := _id(profile.get("id"))
	var nick := _id(profile.get("name"))
	if id.is_empty() or nick.is_empty() or bool(profile.get("faceit_no_account",false)) or profile.has("retired_day"): return {}
	var accounts := _dict(c.get("faceit_accounts"))
	var slot := id
	var operator := id
	var uid := ""
	var locked := false
	if id=="you":
		slot=_id(profile.get("account_id"))
		if slot.is_empty() or accounts.get("active")!=slot: return {}
		var row := _dict(_dict(accounts.get("own")).get(slot))
		if row.is_empty(): return {}
		uid=_id(row.get("account_uid","faceit_you_"+slot))
		locked=bool(row.get("locked",false))
	elif id.begins_with("npc_alt_"):
		var row := _dict(_dict(accounts.get("npc")).get(slot))
		operator=_alias_operator(slot)
		if row.is_empty() or operator.is_empty() or row.get("owner")!=operator: return {}
		uid=_id(row.get("account_uid",slot))
		locked=bool(row.get("locked",false)) or bool(row.get("darknet_contract",false))
	elif id.begins_with("npc_"):
		uid=_id(profile.get("faceit_account_uid","faceit_primary_"+id))
		locked=bool(profile.get("locked",false))
	else: return {}
	if uid.is_empty(): return {}
	var service := _dict(c.get("darknet_service"))
	var contract := _dict(service.get("active")) if operator=="you" else _dict(_dict(service.get("npc_active")).get(operator))
	var owner := operator
	var client := _id(contract.get("client"))
	if not contract.is_empty() and (contract.get("uid")==uid or contract.get("slot")==slot):
		# An inconsistent contract is not evidence of permanent ownership.
		owner=client if contract.get("uid")==uid and contract.get("slot")==slot and contract.get("kind")=="BOOST" and not client.is_empty() and client!=operator else ""
	elif locked:
		owner=""
	return {"account_uid":uid,"operator_id":operator,"owner_id":owner,"slot":slot,"nick":nick}

# Capture at lobby creation on the main thread. A snapshot contains only
# strings; no references to mutable account/person dictionaries survive.
# Separate, match-time speaking eligibility from public recognizability.
# An alias may be operated by a professional without publicly exposing that fact.
static func _chat_profile(c: Dictionary,profile: Dictionary,row: Dictionary) -> Dictionary:
	var operator := str(row.get("operator_id",""))
	var reference: Dictionary=ReferenceNames.REAL_PROFILES.get(operator,{})
	var catalog := StreamerCatalog.lookup_profile(operator)
	var catalog_category := str(catalog.get("category","STREAMER" if not catalog.is_empty() else ""))
	var category := str(profile.get("npc_category",reference.get("category",catalog_category)))
	var original := ChatPersonality.original_name(operator)
	var club := str(_dict(profile.get("career_life")).get("club",profile.get("club","")))
	var day := int(c.get("day",1))
	var active_club := false
	var clubs := _dict(_dict(c.get("club_market")).get("clubs"))
	var team := _dict(clubs.get(club))
	var contracts: Variant=team.get("roster",[])
	if contracts is Array:
		for raw in contracts:
			var deal := _dict(raw)
			if deal.get("id")==operator and int(deal.get("signed_day",day+1))<=day and day<int(deal.get("end",day)):
				active_club=true
				break
	# Recognize professional peers even if an old account snapshot predates signing.
	var pro := category in ["PRO","VETERAN"] or active_club or ChatPersona.is_peer(original)
	var publicly_known := false
	var named_public := false
	var guest_voice := false
	var public_club:=""
	if operator=="you":
		var deal := _dict(_dict(c.get("pro_career")).get("contract"))
		pro=not str(deal.get("tag","")).is_empty() and int(deal.get("start",day+1))<=day and day<int(deal.get("end",day))
		var account := _dict(_dict(_dict(c.get("faceit_accounts")).get("own")).get(str(row.get("slot",""))))
		var uid := str(row.get("account_uid",""))
		publicly_known=pro and row.get("owner_id")==operator and account.get("link_public_uid","")==uid and account.get("link_private_uid","")==uid and not bool(account.get("locked",false)) and not bool(account.get("darknet_contract",false))
		if publicly_known: public_club=str(deal.get("tag",""))
	elif operator==str(profile.get("id","")) and row.get("owner_id")==operator and not bool(profile.get("account_buyer",false)) and not bool(profile.get("is_alias",false)):
		var handle := str(profile.get("public_handle",""))
		var uid := str(row.get("account_uid",""))
		var consent: bool=not uid.is_empty() and profile.get("link_faceit_public_uid","")==uid
		var verified:=not original.is_empty() and handle.to_lower()==original and handle.to_lower()==str(row.get("nick","")).to_lower()
		named_public=category in ["PRO","VETERAN","STREAMER","COMPETITIVE"] and verified
		guest_voice=category=="ATHLETE" and verified
		publicly_known=(pro or category=="STREAMER") and (named_public or (consent and active_club))
		if publicly_known and active_club: public_club=club
	# Only the voice parameters cross into the chat engine; no owner ID or
	# real-world handle is copied from a hidden alias. Internal only.
	var voice := ChatPersonality.traits(operator)
	# Curated public vocabulary is keyed by the original roster reference, not
	# a user-entered nickname. Renamed or secret accounts never inherit it.
	var handle := ""
	if named_public and operator!="you": handle=original
	var delivery := ChatDelivery.freeze(voice,str(row.get("account_uid","")),handle)
	var persona := ChatPersona.freeze(str(row.get("account_uid","")),handle,category,str(profile.get("role",profile.get("preferred_role",""))),str(delivery.get("style",voice["style"])))
	if not handle.is_empty():
		delivery["theme"]=persona["theme"]
		delivery["style"]=persona["style"]
		delivery["researched"]=persona["kind"] in ["PRIOR_REFERENCE","INTERVIEW_EXCERPT"]
	var public_id := operator if named_public else ""
	var speech := ChatSpeech.freeze(str(row.get("account_uid","")),public_id,handle,persona)
	var advanced := AdvancedVoice.freeze(str(row.get("account_uid","")),handle,category)
	var pressure_voice := PressureVoice.freeze(str(row.get("account_uid","")),handle)
	var social_voice := SocialVoice.freeze(str(row.get("account_uid","")),handle)
	var catalog_voice := CatalogVoice.freeze(str(row.get("account_uid","")),public_id,handle,str(profile.get("role",profile.get("preferred_role",""))))
	var snapshot := {"pro":pro,"public_pro":publicly_known,"public_club":public_club,"elo":int(profile.get("elo",0)),"voice":{"style":persona["style"],"sociability":voice["sociability"],"patience":voice["patience"],"ambition":voice["ambition"],"delivery":delivery,"persona":persona,"speech":speech,"advanced_voice":advanced,"pressure_voice":pressure_voice,"social_voice":social_voice,"catalog_voice":catalog_voice}}
	var lines := Conversation.freeze(handle)
	if not lines.is_empty(): snapshot.voice.match_lines=lines.duplicate()
	if named_public or guest_voice: snapshot.voice.match_personal=MatchVoice.freeze(original)
	return snapshot

static func freeze(c: Dictionary, lobby: Dictionary, ours: Array, theirs: Array) -> void:
	var records := {}
	var chat_profiles := {}
	var counts := {}
	var controllers := {}
	var ids := {}
	for raw in ours+theirs:
		if not raw is Dictionary: continue
		var id := _id(raw.get("id"))
		ids[id]=int(ids.get(id,0))+1
		var row := capture(c,raw)
		if row.is_empty(): continue
		var uid: String=row["account_uid"]
		var operator: String=row["operator_id"]
		counts[uid]=int(counts.get(uid,0))+1
		controllers[operator]=int(controllers.get(operator,0))+1
		records[id]=row
		chat_profiles[id]=_chat_profile(c,raw,row)
	for id in records.keys():
		var row: Dictionary=records[id]
		if ids[id]!=1 or counts[row["account_uid"]]!=1 or controllers[row["operator_id"]]!=1: records.erase(id)
	lobby[KEY]=records
	for id in chat_profiles.keys():
		if not records.has(id): chat_profiles.erase(id)
	lobby["_faceit_chat_v1"]=chat_profiles
	lobby["_faceit_chat_revision"]=19

# Legacy lobbies have no stamp: preserve the old slot check in Accounts.
# New stamped lobbies fail closed for the human if the account UID changed.
static func matches_human(c: Dictionary, lobby: Dictionary) -> bool:
	if not lobby.has(KEY): return true
	var row := _dict(_dict(lobby.get(KEY)).get("you"))
	var accounts := _dict(c.get("faceit_accounts"))
	var slot := _id(accounts.get("active"))
	var current := _dict(_dict(accounts.get("own")).get(slot))
	var uid := _id(current.get("account_uid","faceit_you_"+slot))
	return not row.is_empty() and not slot.is_empty() and not current.is_empty() and not uid.is_empty() and row.get("operator_id")=="you" and row.get("slot")==slot and row.get("account_uid")==uid

# Never settle a stamped NPC match against a recycled account slot.
# Read the active inventory directly; retired aliases are not settlement targets.
static func matches_npc(c: Dictionary, lobby: Dictionary, id: String, person: Dictionary) -> bool:
	if not lobby.has(KEY): return true
	var row := _dict(_dict(lobby.get(KEY)).get(id))
	var operator := _alias_operator(id) if id.begins_with("npc_alt_") else id
	if operator.is_empty() or person.is_empty() or person.get("id")!=operator or person.has("retired_day"): return false
	var uid := ""
	if id.begins_with("npc_alt_"):
		var current := _dict(_dict(_dict(c.get("faceit_accounts")).get("npc")).get(id))
		if current.is_empty() or current.get("owner")!=operator: return false
		uid=_id(current.get("account_uid",id))
	else:
		if not id.begins_with("npc_") or bool(person.get("faceit_no_account",false)): return false
		uid=_id(person.get("faceit_account_uid","faceit_primary_"+id))
	return not uid.is_empty() and row.get("operator_id")==operator and row.get("slot")==id and row.get("account_uid")==uid

# Only copy rows for actual participants. Never derive historical identity
# from current inventory, including old and compacted prehistory matches.
static func for_archive(result: Dictionary, board: Array) -> Dictionary:
	var records := _dict(_dict(result.get("lobby")).get(KEY))
	var out := {}
	for raw in board:
		if not raw is Dictionary: continue
		var id := _id(raw.get("id"))
		var row := _dict(records.get(id))
		if row.is_empty() or _id(row.get("account_uid")).is_empty() or _id(row.get("operator_id")).is_empty() or _id(row.get("slot")).is_empty() or _id(row.get("nick")).is_empty(): continue
		out[id]={"account_uid":row["account_uid"],"operator_id":row["operator_id"],"owner_id":_id(row.get("owner_id")),"slot":row["slot"],"nick":row["nick"]}
	return out
