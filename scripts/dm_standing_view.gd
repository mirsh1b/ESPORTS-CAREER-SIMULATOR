extends RefCounted

# One public identity snapshot per render. Never resolve a FACEIT slot
# for a DM name, or keep the roster alive in tree metadata or callbacks.
const Contacts = preload("res://scripts/dm_contact_view.gd")
const Art = preload("res://scripts/visual_assets.gd")
const HIDDEN := "Профиль недоступен"
var names := {}
var people := {}

func snapshot(c: Dictionary,rows: Array) -> void:
	names.clear()
	people.clear()
	var roster: Variant=c.get("faceit_players",[])
	if not roster is Array: return
	var archive := Contacts._archive(c)
	var scope := Contacts.visibility(c)
	var candidates := {}
	for row in rows:
		if not row is Dictionary or not row.get("id") is String: continue
		var id := str(row["id"])
		if id=="you":
			people[id]=c
			names[id]=_own(c)
		elif Contacts.permitted(scope,id):
			candidates[id]=true
	var slots := Contacts.roster_slots(roster,archive,int(c.get("day",1)),candidates,{})
	for id in slots:
		var person := Contacts._person(roster,archive,int(slots[id]),id)
		if person.is_empty(): continue
		people[id]=person
		names[id]=str(person["name"]).strip_edges()

static func _own(c: Dictionary) -> String:
	var accounts: Variant=c.get("faceit_accounts")
	var own: Variant=accounts.get("own") if accounts is Dictionary else null
	var active: Variant=own.get(accounts.get("active")) if own is Dictionary else null
	var nickname: Variant=active.get("name") if active is Dictionary else c.get("player_name")
	if not nickname is String or nickname.strip_edges().is_empty() or nickname=="you": return "Ты"
	return nickname.strip_edges()

func caption(id: String) -> String:
	return str(names.get(id,HIDDEN))

func portrait(c: Dictionary,id: String) -> Texture2D:
	if not names.has(id): return null
	return Art.account_avatar(c,"you") if id=="you" else Art.portrait(id)

func matches(id: String,needle: String) -> bool:
	# All ranks stay in the unfiltered table. Searchable text is the visible
	# nickname; the legacy direct lookup requires a complete public key.
	if needle.is_empty(): return true
	return names.has(id) and (str(names[id]).to_lower().contains(needle) or (id!="you" and id.to_lower()==needle))
