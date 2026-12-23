extends "res://scripts/faceit_world/common.gd"

const Parties = preload("res://scripts/faceit_world/parties.gd")

static func npc_party(career: Dictionary, id: String) -> Array:
	if not Rules.available(career,id,int(career.get("day",1)),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))):
		return []
	for members in Parties.open_npc_parties(career):
		if id in members:
			return members
	return []

# A professional roster is an immediate, reciprocal FACEIT friend group in
# this simulation. Use the actual career-life club tag, never nickname matching.
# Alternate accounts stay account-scoped and do not inherit their owner's team.
static func current_team_friend_ids(c: Dictionary, id: String) -> Array:
	return Rules.current_team_friend_ids(c,id)

# Persisted team links survive transfers; current teammates are included even
# before the next career-save/market synchronization.
static func team_friend_ids(c: Dictionary, id: String) -> Array:
	var out: Array = current_team_friend_ids(c,id)
	var blocked: Array = []
	if id == "you":
		var own_social := Rules.social(c)
		var saved: Variant = own_social.get("team_friends",[])
		if saved is Array:
			out.append_array(saved)
		blocked = own_social.get("blocked",[])
	elif id.begins_with("npc_alt_"):
		var record := Accounts.alias_record(c,id)
		var alias_payload: Variant = record.get("faceit_account_payload",{})
		var alias_social: Variant = alias_payload.get("faceit_social",{}) if alias_payload is Dictionary else {}
		if alias_social is Dictionary:
			if alias_social.get("team_friends",[]) is Array:
				out.append_array(alias_social.get("team_friends",[]))
			if alias_social.get("blocked",[]) is Array:
				blocked = alias_social.get("blocked",[])
	else:
		var person := RosterLookup.active(c.get("faceit_players",[]),id)
		var person_payload: Variant = person.get("faceit_account_payload",{}) if not person.is_empty() else {}
		var person_social: Variant = person_payload.get("faceit_social",person.get("faceit_social",{})) if person_payload is Dictionary else {}
		if person_social is Dictionary:
			if person_social.get("team_friends",[]) is Array:
				out.append_array(person_social.get("team_friends",[]))
			if person_social.get("blocked",[]) is Array:
				blocked = person_social.get("blocked",[])
	var unique: Dictionary = {}
	for raw in out:
		var friend_id := str(raw)
		if friend_id.is_empty() or friend_id == id or friend_id in blocked or Accounts.owner_id(friend_id) in blocked:
			continue
		if friend_id == "you" and id != "you" and Rules.is_blocked(c,id):
			continue
		unique[friend_id] = true
	var result: Array = unique.keys()
	result.sort()
	return result

static func npc_friends(career: Dictionary, id: String) -> Array:
	var by_id := Life.index(career)
	if id.begins_with("npc_alt_"):
		var account:=Accounts.alias_record(career,id)
		var payload: Variant=account.get("faceit_account_payload",{})
		var alias_social: Variant=payload.get("faceit_social",{}) if payload is Dictionary else {}
		var alias_friends: Array=alias_social.get("friends",[]).duplicate() if alias_social is Dictionary and alias_social.get("friends",[]) is Array else []
		alias_friends.append_array(team_friend_ids(career,id))
		for peer in RankedContacts.friend_slots(career,id):
			if not peer in alias_friends: alias_friends.append(peer)
		return alias_friends
	if not by_id.has(id):
		return []
	var p: Dictionary = by_id[id]
	if bool(p.get("faceit_no_account",false)): return []
	var primary_social: Dictionary=p.get("faceit_account_payload",{}).get("faceit_social",p.get("faceit_social",{}))
	var out: Array = []
	if bool(primary_social.get("friendship_v2",false)) and primary_social.get("friends",[]) is Array:
		out.append_array(primary_social.get("friends",[]))
	for peer in RankedContacts.friend_slots(career,id):
		if not peer in out: out.append(peer)
	out.append_array(team_friend_ids(career,id))
	var unique: Dictionary = {}
	for raw in out:
		var friend_id := str(raw)
		if not friend_id.is_empty() and friend_id != id:
			unique[friend_id] = true
	var result: Array = unique.keys()
	result.sort()
	return result

# Public FACEIT friends are account-scoped, plus explicit professional-team links.
# Legacy person-level relationship ledgers are not exposed as account friends.
static func public_npc_friends(c: Dictionary,id: String) -> Array:
	var account: Dictionary={}
	if id.begins_with("npc_alt_"):
		var inventory: Variant=c.get("faceit_accounts")
		if not inventory is Dictionary or not inventory.get("npc") is Dictionary: return []
		var row: Variant=inventory["npc"].get(id)
		if not row is Dictionary or row.get("id")!=id: return []
		account=row
	else:
		account=RosterLookup.active(c.get("faceit_players",[]),id)
	if account.is_empty() or bool(account.get("faceit_no_account",false)) or account.has("retired_day"): return []
	var payload: Variant=account.get("faceit_account_payload",{})
	if not payload is Dictionary: return []
	var social: Variant=payload.get("faceit_social",account.get("faceit_social",{}))
	var out: Array = []
	var blocked: Array = []
	if social is Dictionary:
		if bool(social.get("friendship_v2",false)) and social.get("friends",[]) is Array:
			out.append_array(social.get("friends",[]))
		if social.get("team_friends",[]) is Array:
			out.append_array(social.get("team_friends",[]))
		if social.get("blocked",[]) is Array:
			blocked = social.get("blocked",[])
	out.append_array(team_friend_ids(c,id))
	out.append_array(RankedContacts.friend_slots(c,id))
	var unique: Dictionary = {}
	for raw in out:
		var friend_id := str(raw)
		if friend_id.is_empty() or friend_id == id or friend_id in blocked or Accounts.owner_id(friend_id) in blocked:
			continue
		if friend_id == "you" and Rules.is_blocked(c,id):
			continue
		unique[friend_id] = true
	var result: Array = unique.keys()
	result.sort()
	return result
