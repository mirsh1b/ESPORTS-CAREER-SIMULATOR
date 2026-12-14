extends RefCounted

# A contact is a record on the active FACEIT account, not every name in
# the character-wide rivalry table. Never join these two score sources.
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Career = preload("res://scripts/dm_career.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const Identity = preload("res://scripts/identity_link.gd")
const Lookup = preload("res://scripts/roster_lookup.gd")
const PAGE := 6
const RULES := "Заверши заходы в два разных дня. В каждом нужно провести от 15 полных минут и сыграть не меньше 8 дуэлей с этим соперником. На момент выхода нужен вход в FACEIT. Заблокированные и заглушённые игроки скрыты."
const HEADINGS := ["Сначала недавние","Больше дней","Больше дуэлей"]

static func _permitted(box: Variant,id: String) -> bool:
	if not box is Dictionary: return false
	for field in ["blocked","muted"]:
		var ids: Variant=box.get(field,[])
		if not ids is Array or id in ids: return false
	return true

# DM is public independently of FACEIT sign-in. Contact history is not.
# Use already stored restrictions, without creating LINK inboxes on read.
static func visibility(c: Dictionary) -> Dictionary:
	var social: Variant=c.get("faceit_social",{})
	var inbox: Variant=c.get("link_private_inbox",{})
	if not social is Dictionary or not inbox is Dictionary or inbox.get("version",1)!=1: return {}
	var people: Variant=inbox.get("people",{})
	if not people is Dictionary: return {}
	var uid := Identity.uid_for("you")
	var local: Variant=people.get(uid,{})
	if not local is Dictionary or local.get("owner_uid",uid)!=uid: return {}
	var denied := {}
	for box in [social,local]:
		for field in ["blocked","muted"]:
			var ids: Variant=box.get(field,[])
			if not ids is Array: return {}
			for id in ids:
				if id is String: denied[id]=true
	return {"links":people,"denied":denied}

static func permitted(scope: Dictionary,id: String) -> bool:
	if scope.is_empty() or not Compare._subject(id) or id!=id.strip_edges() or scope["denied"].has(id): return false
	var uid := Identity.uid_for(id)
	if uid.is_empty() or not scope["links"].has(uid): return true
	var other: Variant=scope["links"][uid]
	return other is Dictionary and other.get("owner_uid")==uid and _permitted(other,"you")

static func _scope(c: Dictionary) -> Dictionary:
	if not Accounts.signed_in(c): return {}
	var scope := visibility(c)
	if scope.is_empty(): return {}
	var known: Variant=c.get("faceit_social",{}).get("dm_encounters",{})
	if not known is Dictionary: return {}
	scope["known"]=known
	return scope

static func _eligible(scope: Dictionary,id: String,today: int) -> bool:
	if not permitted(scope,id): return false
	var record: Variant=scope["known"].get(id)
	if not record is Dictionary: return false
	var days := Career._whole(record.get("days"))
	return days>=2 and days<=today

static func _archive(c: Dictionary) -> Dictionary:
	var generations: Variant=c.get("npc_generations")
	var retired: Variant=generations.get("retired") if generations is Dictionary else null
	return retired if retired is Dictionary else {}

static func _person(roster: Array,archive: Dictionary,slot: int,id: String) -> Dictionary:
	if slot>=roster.size(): return {}
	var person: Variant=roster[slot] if slot>=0 else archive.get(id)
	return _identified(person,id)

static func _identified(person: Variant,id: String) -> Dictionary:
	if not person is Dictionary or person.get("id")!=id or not person.get("name") is String: return {}
	if person.get("retirement_reason")=="CATALOG_REMOVED" or bool(person.get("is_alias",false)): return {}
	var nickname := str(person["name"]).strip_edges()
	if nickname.is_empty() or nickname==id: return {}
	return person

# Resolve only a character already visible in DM, never owner_id, an
# alias record, a purchased account or the primary FACEIT presentation.
static func profile(c: Dictionary,id: String) -> Dictionary:
	if id=="you": return c
	if not permitted(visibility(c),id): return {}
	var roster: Variant=c.get("faceit_players",[])
	if not roster is Array: return {}
	var active := Lookup.active(roster,id)
	return _identified(_archive(c).get(id) if active.is_empty() else active,id)

# Always filter the matching subset before counting or slicing pages.
# The same directory cache can outlive a mute or a block.
static func visible_options(c: Dictionary,options: Array) -> Array:
	var scope := visibility(c)
	var allowed := []
	for option in options:
		if permitted(scope,str(option["id"])): allowed.append(option)
	return allowed

# Recheck both the contact and its real roster slot before navigation.
static func current(c: Dictionary,viewer: Array,item: Dictionary) -> Dictionary:
	if Compare.viewer(c)!=viewer: return {}
	var id := str(item["id"])
	if not _eligible(_scope(c),id,int(c.get("day",1))): return {}
	var roster: Variant=c.get("faceit_players",[])
	if not roster is Array: return {}
	var person := _person(roster,_archive(c),int(item["slot"]),id)
	if str(person.get("name","")).strip_edges()!=item["name"]: return {}
	return person

static func _entry(person: Dictionary,slot: int,record: Dictionary,today: int) -> Dictionary:
	var id := str(person["id"])
	var nickname := str(person["name"]).strip_edges()
	var days := Career._whole(record["days"])
	var last := Career._whole(record.get("last_day"))
	if last<days or last>today: last=-1
	var wins := Career._whole(record.get("wins"))
	var losses := Career._whole(record.get("losses"))
	var verified := wins>=0 and losses>=0 and wins+losses>=days*8
	var retired := slot<0 or person.has("retired_day") or bool(person.get("retired",false))
	return {"id":id,"slot":slot,"name":nickname,"key":nickname.to_lower(),"days":days,"last":last,
		"retired":retired,
		"total":wins+losses if verified else -1,"score":"%d : %d"%[wins,losses] if verified else "—"}

# The directory may supply validated slot hints across its own refresh.
# Standings always pass fresh hints, scoped to one visible table.
static func roster_slots(roster: Array,archive: Dictionary,today: int,candidates: Dictionary,prefs: Dictionary) -> Dictionary:
	var old: Dictionary=prefs.get("slots",{})
	var signature := [today,roster.size(),archive.size()]
	var unchanged: bool=prefs.get("signature")==signature
	var missing := {}
	var slots := {}
	for id in candidates:
		var slot := int(old.get(id,-2))
		if slot>=0 and slot<roster.size() and roster[slot] is Dictionary and roster[slot].get("id")==id:
			slots[id]=slot
		elif unchanged and slot==-1:
			slots[id]=-1
		else:
			missing[id]=true
	# One bounded pass for unresolved IDs, never a roster scan per name.
	if not missing.is_empty():
		for slot in roster.size():
			var person: Variant=roster[slot]
			if person is Dictionary and missing.erase(person.get("id")):
				slots[person["id"]]=slot
				if missing.is_empty(): break
		for id in missing: slots[id]=-1
	prefs["slots"]=slots
	prefs["signature"]=signature
	return slots

# Called on opening the contacts tab only. Across a live refresh retain
# plain ID-to-index hints, never profiles or someone else's account data.
static func directory(c: Dictionary,prefs: Dictionary) -> Array:
	var scope := _scope(c)
	var viewer := Compare.viewer(c)
	if prefs.get("viewer")!=viewer or scope.is_empty():
		prefs.clear()
		prefs["viewer"]=viewer
	if scope.is_empty(): return []
	var roster: Variant=c.get("faceit_players",[])
	if not roster is Array: return []
	var today := int(c.get("day",1))
	var archive := _archive(c)
	var candidates := {}
	for id in scope["known"]:
		if id is String and _eligible(scope,id,today): candidates[id]=true
	var slots := roster_slots(roster,archive,today,candidates,prefs)
	var result := []
	for id in slots:
		var person := _person(roster,archive,int(slots[id]),id)
		if not person.is_empty():
			result.append(_entry(person,int(slots[id]),scope["known"][id],today))
	return result

# A stale card cannot leak a newly blocked nickname through the result
# count. Search only existing candidates, never the world or LINK names.
static func matches(c: Dictionary,people: Array,query: String) -> Array:
	var scope := _scope(c)
	var roster: Variant=c.get("faceit_players",[])
	if scope.is_empty() or not roster is Array: return []
	var archive := _archive(c)
	var today := int(c.get("day",1))
	var found := []
	for item in Compare.filter_people(people,query):
		var id := str(item["id"])
		if not _eligible(scope,id,today): continue
		var person := _person(roster,archive,int(item["slot"]),id)
		if str(person.get("name","")).strip_edges()==item["name"]: found.append(item)
	return found

static func ordered(people: Array,order: int) -> void:
	var metric: String=["last","days","total"][order]
	people.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a[metric]!=b[metric]: return int(a[metric])>int(b[metric])
		if a["last"]!=b["last"]: return int(a["last"])>int(b["last"])
		if a["key"]!=b["key"]: return a["key"]<b["key"]
		return a["id"]<b["id"])
