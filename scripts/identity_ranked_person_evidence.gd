extends RefCounted
const EvidenceRules=preload("res://scripts/ranked_match_rules.gd")
const Person = preload("res://scripts/identity_pro_evidence.gd")

# Private, read-only qualification evidence. Never call for public account
# profiles: an operator stamp is not public proof of a disclosed identity.
# Retained settled cards only, not a lifetime total or a new eligibility rule.
static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floorf(float(value))

static func _id(value: Variant) -> bool:
	return value is String and not value.is_empty() and value==value.strip_edges()

static func _settled(row: Dictionary) -> bool:
	return EvidenceRules.settled(row)

static func _participant(card: Dictionary,stamp: Dictionary,id: String) -> Dictionary:
	if EvidenceRules.invalid_legacy(card): return {}
	var board: Variant=card.get("scoreboard")
	if not board is Array or board.size()!=10 or stamp.size()!=10: return {}
	var ids := {}
	var operators := {}
	var uids := {}
	var sides := [0,0]
	var found := {}
	for raw in board:
		if not raw is Dictionary: return {}
		var member: Variant=raw.get("id")
		var side: Variant=raw.get("team")
		if not _id(member) or ids.has(member) or not _integer(side) or int(side) not in [0,1]: return {}
		var entry := _dict(stamp.get(member))
		var operator: Variant=entry.get("operator_id")
		var uid: Variant=entry.get("account_uid")
		var owner: Variant=entry.get("owner_id")
		if not Person.person_id(operator) or not _id(uid) or not _id(entry.get("slot")) or not _id(entry.get("nick")): return {}
		if not owner is String or (not owner.is_empty() and not Person.person_id(owner)): return {}
		if operators.has(operator) or uids.has(uid): return {}
		if member=="you":
			if operator!="you": return {}
		elif str(member).begins_with("npc_alt_"):
			if entry["slot"]!=member or operator=="you": return {}
		elif member!=operator or entry["slot"]!=member: return {}
		ids[member]=true
		operators[operator]=true
		uids[uid]=true
		sides[int(side)]+=1
		if operator==id:
			var rating: Variant=raw.get("rating")
			if not _settled(raw) or not (rating is int or rating is float) or not is_finite(float(rating)) or float(rating)<0.0: return {}
			found={"owner": "OWN" if owner==operator else ("UNKNOWN" if owner.is_empty() else "OTHER"),"side":int(side),"rating":float(rating)}
	return found if sides==[5,5] else {}

static func summary(c: Dictionary,id: String) -> Dictionary:
	if not Person.person_id(id): return {}
	var archive := _dict(c.get("profile_match_archive"))
	var cards := _dict(archive.get("maps"))
	var evidence := _dict(archive.get("identity_by_match"))
	var out := {"maps":0,"own_maps":0,"other_maps":0,"unknown_owner_maps":0,"wins":0,"rating":0.0}
	var sum := 0.0
	var today := int(c.get("day",1))
	for key in evidence:
		# Canonical archive keys only; no numeric aliases or inferred prehistory.
		if not key is String or not key.is_valid_int() or int(key)<1 or str(int(key))!=key: continue
		var stamp := _dict(evidence[key])
		var relevant := false
		for entry in stamp.values():
			if _dict(entry).get("operator_id")==id:
				relevant=true
				break
		if not relevant: continue
		var card := _dict(cards.get(key))
		if not _integer(card.get("day")) or int(card["day"])<1 or int(card["day"])>today: continue
		if not _integer(card.get("our_score")) or not _integer(card.get("enemy_score")): continue
		var a := int(card["our_score"])
		var b := int(card["enemy_score"])
		if a<0 or b<0 or a+b==0: continue
		var person := _participant(card,stamp,id)
		if person.is_empty(): continue
		out["maps"]+=1
		match person["owner"]:
			"OWN": out["own_maps"]+=1
			"OTHER": out["other_maps"]+=1
			_: out["unknown_owner_maps"]+=1
		out["wins"]+=int((a>b and person["side"]==0) or (b>a and person["side"]==1))
		sum+=float(person["rating"])
	if int(out["maps"])>0: out["rating"]=sum/float(out["maps"])
	return out
