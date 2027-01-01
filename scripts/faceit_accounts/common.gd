extends RefCounted

const MatchIdentity = preload("res://scripts/identity_match_session.gd")
const Special = preload("res://scripts/special_npc.gd")
const Schema = preload("res://scripts/save_schema.gd")
const DetailStats = preload("res://scripts/faceit_account_statistics.gd")
const RosterLookup = preload("res://scripts/roster_lookup.gd")
const Registration = preload("res://scripts/faceit_registration.gd")
const AccountMarket = preload("res://scripts/faceit_account_market.gd")
const UIDMigration = preload("res://scripts/identity_uid_migration.gd")
const AltPolicy = preload("res://scripts/npc_alt_policy.gd")
const Blueprint = preload("res://scripts/generation_blueprint.gd")
const LinkConsent = preload("res://scripts/link_faceit_connections.gd")
const REGISTRATION_FEE := Registration.FEE
const LIMIT := AccountMarket.ACCOUNT_LIMIT
const START_ELO := 650
const AVATAR_CHOICES := 30
const NPC_INITIAL := 24
const NPC_LIMIT := 40
const NPC_MATCH_CHANCE := 0.035
const NICK_ROOTS := ["void", "haku", "mako", "stark", "silk", "naviq", "riven", "cinder", "mello", "qiro", "kest", "mizu", "zen", "revo", "lumen", "sain", "tempo", "vesper", "echo", "kairo", "jett", "tide", "rask", "nox", "drake", "astra", "frost", "skye"]
const NICK_ENDINGS := ["", "x", "q", "7", "99", "ix", "zz", "on", "1k", "e", "v", "us", "17", "en", "r"]
const ACCOUNT_KEYS := ["elo", "matches", "wins", "losses", "streak", "history", "faceit_history", "last_match", "stats_totals", "map_stats", "match_archive", "peak_elo", "darknet_boosted_elo", "darknet_boost_base_elo", "darknet_boost_match_start", "faceit_season", "faceit_social", "legacy_last_match"]

# Account-owned lifetime result counters. Legacy saves may lack old results;
# preserve the known counts rather than inventing outcomes for missing maps.
static func result_totals(record: Dictionary) -> Dictionary:
	var payload: Dictionary=record.get("faceit_account_payload",{})
	if not payload.is_empty(): return {"wins":int(payload.get("wins",0)),"losses":int(payload.get("losses",0))}
	if record.get("faceit_result_totals") is Dictionary: return record["faceit_result_totals"].duplicate()
	var totals: Dictionary={"wins":0,"losses":0}
	for row in record.get("history",[]):
		if row is Dictionary and row.has("won"):
			var key:="wins" if bool(row["won"]) else "losses"
			totals[key]=int(totals[key])+1
	return totals

static func record_result(record: Dictionary,won: bool) -> void:
	var totals:=result_totals(record)
	var key:="wins" if won else "losses"
	totals[key]=int(totals[key])+1
	if record.has("faceit_account_payload"):
		record["faceit_account_payload"]["wins"]=totals["wins"]
		record["faceit_account_payload"]["losses"]=totals["losses"]
	else: record["faceit_result_totals"]=totals

static func _capture(c: Dictionary) -> Dictionary:
	var data := {}
	for key in ACCOUNT_KEYS:
		if c.has(key):
			var value = c[key]
			data[key] = value.duplicate(true) if value is Dictionary or value is Array else value
	return data

static func _fresh() -> Dictionary:
	return {"elo": START_ELO, "matches": 0, "wins": 0, "losses": 0, "streak": 0, "history": [], "faceit_history": [], "last_match": {}, "stats_totals": {}, "map_stats": {}, "match_archive": [], "peak_elo": START_ELO, "darknet_boosted_elo": 0, "darknet_boost_base_elo": 0, "darknet_boost_match_start": 0, "faceit_season": {}, "faceit_social": {"friends": [], "friendship_v2": true}, "legacy_last_match": {}}

# Only the game's read-only validator can share untouched branches.
# Unknown callbacks and migrations keep their original isolation.
static func can_stage(c: Dictionary, persist: Callable) -> bool:
	if persist.get_method()!=&"stage_career": return false
	var saver:=persist.get_object() as Node
	if not is_instance_valid(saver) or not saver.is_inside_tree() or saver.get_node_or_null("/root/SaveManager")!=saver: return false
	if persist!=Callable(saver,"stage_career"): return false
	var ac: Variant=c.get("faceit_accounts")
	if not ac is Dictionary or not ac.get("account_schema_v5",false) or not ac.get("account_schema_v4",false): return false
	if not ac.get("npc") is Dictionary or not ac.get("own") is Dictionary: return false
	var active:=str(ac.get("active",""))
	return ac.own.has(active) or (active.is_empty() and ac.own.is_empty())

# Picker positions and Schema.fill can write to slot and data keys.
# Activation already detaches the switched accounts' nested statistics.
static func copy_slots(own: Dictionary) -> Dictionary:
	var slots:=own.duplicate()
	for slot in slots:
		var row: Dictionary=own[slot].duplicate()
		if row.get("data") is Dictionary: row["data"]=row["data"].duplicate()
		slots[slot]=row
	return slots

# Top-level account fields are the active account's live state. Inactive data
# is copied on switch, so gameplay and existing save code need no parallel ledger.
static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("faceit_accounts", {}) if c.get("faceit_accounts", {}) is Dictionary else {}
	var current_schema := bool(s.get("account_schema_v5", false))
	if current_schema and bool(s.get("account_schema_v4", false)) and s.get("own") is Dictionary and s.get("npc") is Dictionary:
		if s["own"].has(str(s.get("active", ""))) or (s["own"].is_empty() and str(s.get("active", "")).is_empty()):
			for key in ["darknet_boosted_elo","darknet_boost_base_elo","darknet_boost_match_start"]:
				if not c.has(key): c[key]=0
			return s
	if not s.get("own", {}) is Dictionary:
		s["own"] = {}
	var own: Dictionary = s.get("own", {})
	# Only legacy careers need their historical primary account imported.
	# An explicit empty v5 inventory is valid: never mint a replacement.
	if not current_schema and (not own.get("main", {}) is Dictionary or own.get("main", {}).is_empty()):
		own["main"] = {"name": str(c.get("player_name", "ROOKIE")), "created": int(c.get("day", 1)), "data": {}}
	var active := str(s.get("active", "main" if not current_schema else ""))
	if not own.has(active) or not own[active] is Dictionary:
		if not current_schema and (active == "main" or active.begins_with("alt_")):
			own[active] = {"name": str(c.get("player_name", "ROOKIE")) if active == "main" else active, "created": int(c.get("day", 1)), "data": {}}
		else:
			active = "main" if not current_schema and own.has("main") else ""
	var next_serial := UIDMigration._counter(s.get("next_alt_serial", 1))
	for id in own.keys():
		if not own[id] is Dictionary:
			own.erase(id)
			continue
		var row: Dictionary = own[id]
		var local_id := str(id)
		if local_id.begins_with("alt_") and local_id.trim_prefix("alt_").is_valid_int():
			next_serial = maxi(next_serial, int(local_id.trim_prefix("alt_")) + 1)
		Schema.fill(row, {"account_uid": "faceit_you_" + local_id, "owner": "you"})
		if not row.get("name", "") is String or str(row.get("name", "")).is_empty():
			row["name"] = str(c.get("player_name", "ROOKIE")) if id == "main" else str(id)
		if not (row.get("created") is int or row.get("created") is float):
			row["created"] = int(c.get("day", 1))
		if not row.get("data", {}) is Dictionary:
			row["data"] = {}
		elif not row.has("data"):
			row["data"] = {}
		if id != active:
			Schema.fill(row["data"], _fresh())
			for key in ["history", "faceit_history", "match_archive"]:
				row["data"][key] = Schema.dictionary_rows(row["data"][key])
			var last: Dictionary = row["data"]["last_match"]
			if not last.is_empty() and not Schema.valid_match(last):
				row["data"]["legacy_last_match"] = last
				row["data"]["last_match"] = {}
	# Preserve a valid inactive snapshot if a newer save has no active slot.
	# Never copy the stale top-level rating into an unrelated account.
	if active.is_empty() and not own.is_empty():
		active = str(own.keys()[0])
		var recovered: Dictionary = own[active]["data"]
		Schema.fill(recovered, _fresh())
		for key in ACCOUNT_KEYS:
			var v = recovered[key]
			c[key] = v.duplicate(true) if v is Dictionary or v is Array else v
		own[active]["data"] = {}
		s["signed_in"] = false
	if own.is_empty():
		active = ""
		s["signed_in"] = false
	s["active"] = active
	s["own"] = own
	s["next_alt_serial"] = next_serial
	if not s.get("npc", {}) is Dictionary or not s.has("npc"):
		s["npc"] = {}
	for id in s["npc"].keys():
		if not s["npc"][id] is Dictionary:
			s["npc"].erase(id)
			continue
		var record: Dictionary = s["npc"][id]
		Schema.fill(record, {"id": str(id), "owner": owner_id(str(id)), "name": str(id), "elo": START_ELO, "matches": 0, "history": [], "created": int(c.get("day", 1)), "peak_elo": START_ELO})
		record["history"] = Schema.dictionary_rows(record["history"])
	if not s.has("seeded") or not s["seeded"] is bool:
		s["seeded"] = not s["npc"].is_empty()
	if not (s.get("minted_elo") is int or s.get("minted_elo") is float):
		s["minted_elo"] = 0
		for alias in s["npc"].values():
			if alias is Dictionary:
				s["minted_elo"] = int(s["minted_elo"]) + int(alias.get("elo", 0))
	s["startup_schema_v3"] = true
	s["account_schema_v4"] = true
	s["account_schema_v5"] = true
	Schema.fill(s, {"registration_income": 0, "paid_registrations": 0, "next_npc_serial": {}})
	# Restore allocation high-water marks from transferred and historical UIDs.
	UIDMigration.repair(c,s)
	c["faceit_accounts"] = s
	return s

static func active_id(c: Dictionary) -> String:
	return str(state(c)["active"])

static func nickname(c: Dictionary) -> String:
	var s := state(c)
	return str(s["own"].get(s["active"], {}).get("name", c.get("player_name", "ROOKIE")))

static func value(c: Dictionary, id: String, key: String, fallback = null):
	var s := state(c)
	if not s["own"].has(id):
		return fallback
	if id == s["active"]:
		return c.get(key, fallback)
	return s["own"].get(id, {}).get("data", {}).get(key, fallback)

static func primary(c: Dictionary, key: String, fallback = null):
	var s := state(c)
	return value(c, "main" if s["own"].has("main") else str(s["active"]), key, fallback)

static func valid_name(c: Dictionary, raw: String, exclude: String = "") -> bool:
	var name := raw.strip_edges()
	if name.length() < 2 or name.length() > 20:
		return false
	for i in range(name.length()):
		var code := name.unicode_at(i)
		if code < 32 or code == 127 or code in [0x2028, 0x2029, 0x202d, 0x202e]:
			return false
	var s := state(c)
	for id in s["own"]:
		if id == exclude:
			continue
		var account: Variant = s["own"].get(id, {})
		if account is Dictionary and str(account.get("name", "")).nocasecmp_to(name) == 0:
			return false
	for p in c.get("faceit_players", []):
		if not p is Dictionary:
			continue
		var player_name := str(p.get("name", ""))
		var faceit_name := str(p.get("faceit_name", ""))
		if player_name.nocasecmp_to(name) == 0 or faceit_name.nocasecmp_to(name) == 0:
			return false
	for p in s["npc"].values():
		if p is Dictionary and str(p.get("name", "")).nocasecmp_to(name) == 0:
			return false
	var generations: Dictionary = c.get("npc_generations", {})
	for key in ["retired", "retired_aliases"]:
		for p in generations.get(key, {}).values():
			if p is Dictionary and (str(p.get("name", "")).nocasecmp_to(name) == 0 or str(p.get("faceit_name", "")).nocasecmp_to(name) == 0):
				return false
	return true

# Separate name draws from gameplay. A collision never appends a physical
# person's ID or changes the serial used by the account ownership ledger.
static func npc_nickname(c: Dictionary, key: String, preferred: String = "", reserved: Dictionary = {}) -> String:
	var history: Variant = c.get("world_prehistory", {})
	var seed := str(history.get("generation_seed", "")) if history is Dictionary else ""
	var rng := Blueprint.rng_for(seed, "nickname/" + key)
	var candidate := preferred if not preferred.is_empty() else Blueprint.nickname(rng)
	var attempt := 0
	var stem := str(Blueprint.ROOTS[rng.randi_range(0, Blueprint.ROOTS.size()-1)])
	var suffix := rng.randi_range(10, 99)
	while reserved.has(candidate.to_lower()) or not valid_name(c, candidate):
		attempt += 1
		candidate = Blueprint.nickname(rng) if attempt <= 24 else stem + str(suffix + attempt)
	return candidate

# Only fix the exact machine-generated name attached to its original UID.
# After a sale the current holder/slot is not necessarily the creator.
static func repair_registered_nickname(c: Dictionary, row: Dictionary, uid: String, field: String = "name") -> void:
	if not uid.begins_with("faceit_registered_npc_"): return
	var tail := uid.trim_prefix("faceit_registered_npc_")
	if row.get(field) != "new_" + tail: return
	var parts := tail.split("_")
	if parts.size() != 2 or UIDMigration._serial(parts[1]) == 0: return
	if not parts[0].is_valid_int() or int(parts[0]) < 0 or ("%04d" % int(parts[0])) != parts[0]: return
	row[field] = npc_nickname(c, uid)

static func rename_first(c: Dictionary, raw: String) -> bool:
	if active_id(c) != "main" or int(c.get("matches", 0)) > 0 or not valid_name(c, raw, "main"):
		return false
	state(c)["own"]["main"]["name"] = raw.strip_edges()
	return true

# Queue ownership is persisted, so callers outside the UI cannot switch a
# live ranked session. UI-only activities are checked by the controller.
static func session_busy(c: Dictionary) -> bool:
	var queue: Dictionary = c.get("shared_faceit_queue", {})
	return str(queue.get("human", {}).get("phase", "")) in ["SEARCHING", "OFFER", "PLAYING"]

static func switch(c: Dictionary, id: String) -> bool:
	if id == active_id(c):
		return false
	return sign_in(c, id)

static func _activate(c: Dictionary, id: String) -> bool:
	var s := state(c)
	var previous := str(s["active"])
	if previous == id or not s["own"].has(id):
		return false
	if s["own"].has(previous):
		s["own"][previous]["data"] = _capture(c)
	var data: Dictionary = s["own"][id]["data"]
	Schema.fill(data, _fresh())
	for key in ACCOUNT_KEYS:
		if data.has(key):
			var v = data[key]
			c[key] = v.duplicate(true) if v is Dictionary or v is Array else v
	s["own"][id]["data"] = {}
	s["active"] = id
	return true

static func has_account(c: Dictionary) -> bool:
	var s := state(c)
	return s["own"].has(str(s["active"]))

static func can_afford_registration(c: Dictionary) -> bool:
	return Registration.can_pay(c)

static func reserved_slots(c: Dictionary) -> int:
	return 1 if c.get("darknet_service",{}).get("npc_clients",{}).has("you") else 0

static func free_slots(c: Dictionary) -> int:
	return maxi(0,LIMIT-state(c)["own"].size()-reserved_slots(c))

# Display positions are local to the holder. Never derive UIDs or alt serials
# from a reusable position. Older saves use main first, then natural serial order.
const RESERVED := "@return"

static func picker_slots(c: Dictionary, remember := false) -> Array[String]:
	var own: Dictionary = state(c)["own"]
	var slots: Array[String] = []
	slots.resize(LIMIT)
	slots.fill("")
	var pending: Array[String] = []
	if reserved_slots(c)>0:
		var service: Dictionary = c["darknet_service"]
		var job: Dictionary = service.get("npc_active",{}).get(service["npc_clients"]["you"],{})
		var pos := int(job.get("return_meta",{}).get("picker_slot",LIMIT))
		slots[clampi(pos,1,LIMIT)-1] = RESERVED
	for key in own:
		var index := int(own[key].get("picker_slot",0))-1
		if index>=0 and index<LIMIT and slots[index].is_empty():
			slots[index] = key
		else:
			pending.append(key)
	pending.sort_custom(func(a: String,b: String):
		if a=="main" or b=="main": return a=="main" and b!="main"
		return a.naturalcasecmp_to(b)<0)
	for key in pending:
		var index := slots.find("")
		if index<0: break
		slots[index] = key
		if remember: own[key]["picker_slot"] = index+1
	return slots

static func _pin_hash(salt: String, pin: String) -> String:
	return (salt + ":" + pin).sha256_text()

static func sign_in(c: Dictionary, id: String, pin: String = "") -> bool:
	var s := state(c)
	if session_busy(c) or not s["own"].has(id):
		return false
	var account: Dictionary = s["own"][id]
	var digest := str(account.get("pin_digest",""))
	if not digest.is_empty() and _pin_hash(str(account.get("pin_salt","")),pin) != digest:
		return false
	if id != str(s["active"]) and not _activate(c,id):
		return false
	s["signed_in"] = true
	return true

static func owner_id(id: String) -> String:
	# npc_alt_0123_1 -> npc_0123. No aliases are ever added to the identity database.
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size() == 4:
			return "npc_" + parts[2]
	return id

const _EMPTY_JOBS: Dictionary={}
const INVESTIGATION_METHODS := ["HISTORY", "STYLE", "CONTACTS", "ASK"]
const CLUE_LABELS := {"HISTORY": "Recent results and account activity", "STYLE": "Role and play-style similarities", "CONTACTS": "Shared competitive contacts", "ASK": "Private conversation"}
