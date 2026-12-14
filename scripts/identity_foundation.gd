extends RefCounted

# Internal, career-scoped identity keys. Not a public profile or knowledge API.
# The existing roster and inventory remain authoritative during migration.
static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _id(value: Variant) -> String:
	return value if value is String and not value.strip_edges().is_empty() else ""

static func person_keys(person_id: String) -> Dictionary:
	if _id(person_id).is_empty(): return {}
	return {"person_id":person_id,"link_uid":"link:"+person_id,"darknet_uid":"darknet:"+person_id}

static func _account(out: Dictionary, uid: String, holder: String, slot: String) -> void:
	if uid.is_empty() or holder.is_empty() or slot.is_empty() or not out["people"].has(holder):
		out["issues"].append("INVALID_ACCOUNT:"+holder+":"+slot)
		return
	if out["conflicts"].has(uid) or out["accounts"].has(uid):
		out["conflicts"][uid]=true
		out["accounts"].erase(uid)
		return
	out["accounts"][uid]={"account_uid":uid,"owner_id":holder,"holder_id":holder,"slot":slot,"loan":false}

static func _loan(out: Dictionary, row: Dictionary, executor: String, seen: Dictionary) -> void:
	var uid := _id(row.get("uid"))
	var client := _id(row.get("client"))
	var slot := _id(row.get("slot"))
	var entry: Dictionary=out["accounts"].get(uid,{})
	# A malformed contract must not silently turn a loan into permanent ownership.
	if entry.is_empty() or seen.has(uid) or row.get("kind")!="BOOST" or client==executor or not out["people"].has(client) or entry.get("holder_id")!=executor or entry.get("slot")!=slot:
		out["issues"].append("INVALID_LOAN:"+uid)
		if not uid.is_empty():
			out["conflicts"][uid]=true
			out["accounts"].erase(uid)
		return
	seen[uid]=true
	entry["owner_id"]=client
	entry["loan"]=true

# Derived snapshot of normalized legacy inventory. No mutation, account creation,
# inferred public identity, or persistence of a second ownership ledger.
static func snapshot(c: Dictionary) -> Dictionary:
	return _snapshot(c,true)

# The daily LINK review only consumes accounts, conflicts and issues.
# Person membership is still validated for every account and loan.
static func ownership_snapshot(c: Dictionary) -> Dictionary:
	return _snapshot(c,false)

static func _snapshot(c: Dictionary,include_people: bool) -> Dictionary:
	var out := {"people":{},"accounts":{},"conflicts":{},"issues":[]}
	var people: Dictionary=out["people"]
	people["you"]=person_keys("you") if include_people else true
	var players: Variant=c.get("faceit_players",[])
	var active := {}
	if players is Array:
		for raw in players:
			var p := _dict(raw)
			var id := _id(p.get("id"))
			if id.is_empty() or id=="you" or active.has(id):
				out["issues"].append("INVALID_PERSON:"+id)
				continue
			active[id]=true
			people[id]=person_keys(id) if include_people else true
			if not bool(p.get("faceit_no_account",false)) and not p.has("retired_day"):
				_account(out,_id(p.get("faceit_account_uid","faceit_primary_"+id)),id,id)
	else:
		out["issues"].append("INVALID_ROSTER")
	var generations := _dict(c.get("npc_generations"))
	var retired := _dict(generations.get("retired"))
	for key in retired:
		var id := _id(key)
		if id.is_empty() or id=="you" or active.has(id) or not retired[key] is Dictionary:
			out["issues"].append("INVALID_RETIRED_PERSON:"+id)
			continue
		people[id]=person_keys(id) if include_people else true
	var accounts := _dict(c.get("faceit_accounts"))
	if not bool(accounts.get("account_schema_v5",false)) or not accounts.get("own") is Dictionary or not accounts.get("npc") is Dictionary:
		out["issues"].append("UNNORMALIZED_ACCOUNTS")
	var own := _dict(accounts.get("own"))
	for key in own:
		var slot := _id(key)
		var row := _dict(own[key])
		_account(out,_id(row.get("account_uid","faceit_you_"+slot)) if own[key] is Dictionary else "","you",slot)
	var aliases := _dict(accounts.get("npc"))
	for key in aliases:
		var slot := _id(key)
		var row := _dict(aliases[key])
		var holder := _id(row.get("owner"))
		if not active.has(holder):
			out["issues"].append("INVALID_ALIAS_HOLDER:"+slot)
			continue
		_account(out,_id(row.get("account_uid",slot)),holder,slot)
	var service := _dict(c.get("darknet_service"))
	var seen := {}
	var human := _dict(service.get("active"))
	if not human.is_empty(): _loan(out,human,"you",seen)
	var workers := _dict(service.get("npc_active"))
	for key in workers:
		_loan(out,_dict(workers[key]),_id(key),seen)
	if not include_people: out.erase("people")
	return out
