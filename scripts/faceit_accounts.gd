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

static func create(c: Dictionary, raw: String, position := 0) -> bool:
	var s := state(c)
	if session_busy(c) or free_slots(c)==0 or not valid_name(c, raw) or not Registration.can_pay(c):
		return false
	var slots := picker_slots(c)
	if position==0: position = slots.find("")+1
	if position<1 or position>LIMIT or not slots[position-1].is_empty(): return false
	var serial := maxi(1, int(s.get("next_alt_serial", 1)))
	var id := "alt_%d" % serial
	while s["own"].has(id):
		serial += 1
		id = "alt_%d" % serial
	# All checks precede the debit; insertion and switch are synchronous.
	if not Registration.charge(c, s):
		return false
	picker_slots(c,true)
	s["next_alt_serial"] = serial + 1
	var had_account: bool = s["own"].has(str(s["active"]))
	s["own"][id] = {"picker_slot":position, "account_uid": "faceit_you_" + id, "owner": "you", "name": raw.strip_edges(), "created": int(c.get("day", 1)), "data": _fresh()}
	# No active account exists to snapshot after the last account was lost.
	# Install the fresh data directly before state() can repair the selection.
	if not had_account:
		var data := _fresh()
		for key in ACCOUNT_KEYS:
			c[key] = data[key]
		s["own"][id]["data"] = {}
		s["active"] = id
		s["signed_in"] = true
		return true
	if not _activate(c, id):
		return false
	s["signed_in"] = true
	return true

# This is a local simulated platform session, not a real FACEIT login.
# Existing saves keep their currently selected account; no external credentials.
static func signed_in(c: Dictionary) -> bool:
	return has_account(c) and bool(state(c).get("signed_in",true))

static func sign_out(c: Dictionary) -> void:
	if not session_busy(c):
		state(c)["signed_in"] = false

static func _valid_pin(pin: String) -> bool:
	if pin.length() < 4 or pin.length() > 8:
		return false
	for i in range(pin.length()):
		if pin.unicode_at(i) < 48 or pin.unicode_at(i) > 57:
			return false
	return true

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

# Permanently remove a local account, never the character or wallet.
static func delete_owned(c: Dictionary, id: String, pin: String = "") -> bool:
	var s := state(c)
	if session_busy(c) or not s["own"].has(id):
		return false
	var account: Dictionary = s["own"][id]
	if not LinkConsent.can_delete_own_account(c,id): return false
	if bool(account.get("locked", false)) or bool(account.get("darknet_contract",false)):
		return false
	var digest := str(account.get("pin_digest", ""))
	if not digest.is_empty() and _pin_hash(str(account.get("pin_salt", "")), pin) != digest:
		return false
	var uid := str(account.get("account_uid", "faceit_you_" + id))
	if c.get("darknet_service",{}).get("posted_uids",{}).has(uid): return false
	var listings: Dictionary = c.get("darknet_market", {}).get("listings", {})
	if listings.has(uid) and str(listings[uid].get("seller", "")) == "you":
		listings.erase(uid)
	LinkConsent.cancel_pending(c,"you",id,uid)
	picker_slots(c,true)
	s["own"].erase(id)
	if str(s["active"]) == id:
		s["active"] = ""
		s["signed_in"] = false
		var data := _fresh()
		if not s["own"].is_empty():
			var next := str(s["own"].keys()[0])
			data.merge(s["own"][next]["data"], true)
			s["own"][next]["data"] = {}
			s["active"] = next
		for key in ACCOUNT_KEYS:
			c[key] = data[key]
	return true


# Transaction boundary for UI entry points. Only account-local state and the
# wallet are copied, not the NPC world. The disk writer receives the proposed
# career; failed writes or rejected credentials leave the live session intact.
static func transition(c: Dictionary, action: String, value: String, pin: String, persist: Callable, position := 0) -> String:
	if session_busy(c):
		return "BUSY"
	if not persist.is_valid():
		return "SAVE_FAILED"
	var original := state(c)
	var staged := c.duplicate()
	var accounts := original.duplicate()
	accounts["own"] = original["own"].duplicate(true)
	staged["faceit_accounts"] = accounts
	if action == "create":
		staged["pro_career"] = c.get("pro_career", {}).duplicate()
	if action == "delete" and c.get("darknet_market") is Dictionary:
		var market: Dictionary = c["darknet_market"].duplicate()
		market["listings"] = market.get("listings", {}).duplicate()
		staged["darknet_market"] = market
	var accepted := false
	match action:
		"create":
			accepted = create(staged, value, position)
		"switch":
			accepted = sign_in(staged, value, pin)
		"rename":
			accepted = signed_in(staged) and rename_first(staged, value)
		"delete":
			accepted = delete_owned(staged, value, pin)
		"logout":
			sign_out(staged)
			accepted = true
	if not accepted:
		return "REJECTED"
	if not bool(persist.call(staged)):
		return "SAVE_FAILED"
	c["faceit_accounts"] = staged["faceit_accounts"]
	if action == "create":
		c["pro_career"] = staged["pro_career"]
	if action == "delete":
		if staged.has("darknet_market"): c["darknet_market"] = staged["darknet_market"]
		if staged.has(LinkConsent.DISCLOSURE_PENDING): c[LinkConsent.DISCLOSURE_PENDING]=staged[LinkConsent.DISCLOSURE_PENDING]
		else: c.erase(LinkConsent.DISCLOSURE_PENDING)
	for key in ACCOUNT_KEYS:
		if staged.has(key):
			c[key] = staged[key]
	return "OK"

# A delayed result must never settle against another account's active data.
# Missing account_id is accepted only for old lobby fixtures / legacy records.
static func matches_session(c: Dictionary, lobby: Dictionary) -> bool:
	if not has_account(c):
		return false
	for member in lobby.get("ours", []) + lobby.get("theirs", []):
		if str(member.get("id", "")) == "you":
			return str(member.get("account_id", active_id(c))) == active_id(c) and MatchIdentity.matches_human(c,lobby)
	return false

static func set_local_pin(c: Dictionary, old_pin: String, new_pin: String) -> bool:
	if not signed_in(c):
		return false
	var s := state(c)
	var account: Dictionary = s["own"][s["active"]]
	if bool(account.get("locked",false)): return false
	var digest := str(account.get("pin_digest",""))
	if not digest.is_empty() and _pin_hash(str(account.get("pin_salt","")),old_pin) != digest:
		return false
	if not new_pin.is_empty() and not _valid_pin(new_pin):
		return false
	if new_pin.is_empty():
		account.erase("pin_digest")
		account.erase("pin_salt")
	else:
		var salt := ("%s/%s/%d" % [c.get("player_name",""),s["active"],Time.get_ticks_usec()]).sha256_text()
		account["pin_salt"] = salt
		account["pin_digest"] = _pin_hash(salt,new_pin)
	return true

static func avatar_choice(c: Dictionary, id: String = "") -> int:
	var s := state(c)
	var key := str(s["active"]) if id.is_empty() else id
	var account: Dictionary = s["own"].get(key,{})
	return clampi(int(account.get("avatar_choice",-1)),-1,AVATAR_CHOICES-1)

static func set_avatar(c: Dictionary, choice: int) -> bool:
	if not signed_in(c) or choice < 0 or choice >= AVATAR_CHOICES:
		return false
	var s := state(c)
	if bool(s["own"][s["active"]].get("locked",false)): return false
	s["own"][s["active"]]["avatar_choice"] = choice
	return true

static func owner_id(id: String) -> String:
	# npc_alt_0123_1 -> npc_0123. No aliases are ever added to the identity database.
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size() == 4:
			return "npc_" + parts[2]
	return id

static func owner(c: Dictionary, id: String) -> Dictionary:
	var target := owner_id(id)
	var active := RosterLookup.active(c.get("faceit_players",[]),target)
	return c.get("npc_generations", {}).get("retired", {}).get(target, {}) if active.is_empty() else active

static func alias_record(c: Dictionary, id: String) -> Dictionary:
	var active: Dictionary = state(c)["npc"].get(id, {})
	return c.get("npc_generations", {}).get("retired_aliases", {}).get(id, {}) if active.is_empty() else active

static func aliases_for(c: Dictionary, id: String) -> Array:
	var result: Array = []
	for a in state(c)["npc"].values():
		if a["owner"] == id:
			result.append(a)
	return result

static func _create_npc(c: Dictionary, p: Dictionary, rng: RandomNumberGenerator, established: bool, motive: Dictionary = {}) -> bool:
	if LinkConsent.public_identity(p): return false
	var s := state(c)
	var existing := aliases_for(c, str(p["id"]))
	if bool(p.get("faceit_no_account",false)): return false
	if existing.size() >= LIMIT - 1 or s["npc"].size() >= NPC_LIMIT:
		return false
	var owner_key := str(p["id"])
	var services: Dictionary=c.get("darknet_service",{})
	if owner_key in [str(services.get("active",{}).get("client","")),str(services.get("active",{}).get("helper",""))] or services.get("npc_clients",{}).has(owner_key) or services.get("npc_active",{}).has(owner_key) or services.get("npc_helpers",{}).has(owner_key): return false
	if Special.is_identity(owner_key): return false
	if not established and not Registration.can_pay(c, owner_key):
		return false
	var serials: Dictionary = s["next_npc_serial"]
	var serial := maxi(existing.size() + 1, int(serials.get(owner_key, 1)))
	var prefix := "npc_alt_%s_" % owner_key.trim_prefix("npc_")
	var id := prefix + str(serial)
	var retired: Dictionary = c.get("npc_generations", {}).get("retired_aliases", {})
	while s["npc"].has(id) or retired.has(id):
		serial += 1
		id = prefix + str(serial)
	var name := ""
	for attempt in range(30):
		var candidate: String = NICK_ROOTS[rng.randi_range(0, NICK_ROOTS.size() - 1)] + NICK_ENDINGS[rng.randi_range(0, NICK_ENDINGS.size() - 1)]
		if valid_name(c, candidate):
			name = candidate
			break
	if name.is_empty():
		return false
	var elo := rng.randi_range(650, 1050) if established else START_ELO
	var history: Array = []
	# Historical pre-career aliases are imports, not new registrations.
	if not established and not Registration.charge(c, s, owner_key):
		return false
	serials[owner_key] = serial + 1
	s["npc"][id] = {"id": id, "owner": p["id"], "name": name, "elo": elo, "matches": history.size(), "history": history, "created": int(c.get("day", 1)), "peak_elo": elo}
	s["npc"][id]["alt_origin"] = {"owner":owner_key,"day":int(c.get("day",1)),"reason":"HISTORICAL_IMPORT" if established else str(motive.get("reason","UNRECORDED")),"inputs":motive.get("inputs",{}).duplicate(true)}
	s["minted_elo"] = int(s["minted_elo"]) + elo
	return true

static func _candidates(c: Dictionary) -> Array:
	return c.get("faceit_players", []).filter(func(p: Dictionary) -> bool:
		return not LinkConsent.public_identity(p) and not bool(p.get("faceit_no_account",false)) and not Special.is_identity(str(p["id"])) and int(p["elo"]) >= 1750 and float(p["skill"]) >= 55.0 and not bool(p.get("account_buyer", false)) and aliases_for(c, str(p["id"])).size() < LIMIT - 1)

static func ensure_npcs(c: Dictionary) -> void:
	var s := state(c)
	if not bool(s.get("registered_nicknames_v1", false)):
		# Active NPC accounts only. Save human purchases, ongoing loans, LINK
		# identities, archives and completed match snapshots exactly as recorded.
		for p in c.get("faceit_players", []):
			if not p is Dictionary or p.has("retired_day") or bool(p.get("retired", false)) or bool(p.get("faceit_no_account", false)): continue
			if bool(p.get("locked", false)) or bool(p.get("darknet_contract", false)): continue
			repair_registered_nickname(c, p, str(p.get("faceit_account_uid", "")), "faceit_name")
		for row in s["npc"].values():
			if not row is Dictionary or row.has("retired_day") or bool(row.get("locked", false)) or bool(row.get("darknet_contract", false)): continue
			repair_registered_nickname(c, row, str(row.get("account_uid", "")))
		s["registered_nicknames_v1"] = true
	if bool(s["seeded"]):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 850219
	var candidates := _candidates(c)
	while s["npc"].size() < NPC_INITIAL and not candidates.is_empty():
		var p: Dictionary = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		_create_npc(c, p, rng, true)
	s["seeded"] = true

static func daily(c: Dictionary, day: int) -> void:
	var s := state(c)
	# A convicted identity cannot play while suspended. On return, some create a
	# new FACEIT account at the normal starting rating; prior history is retained.
	for p in c.get("faceit_players",[]):
		var expiry := int(p.get("_ac_banned_until",0))
		if expiry<=0 or day<expiry or bool(p.get("_ac_return_checked",false)): continue
		# A broke NPC does not receive a free replacement after a ban.
		if not Registration.can_pay(c, str(p["id"])):
			continue
		p["_ac_return_checked"]=true
		p.erase("_ac_return_account")
		p.erase("_ac_return_expiry")
		var return_rng := RandomNumberGenerator.new()
		return_rng.seed=("%s/%d/ac-return" % [p["id"],expiry]).hash()
		if AltPolicy.return_willing(p,expiry) and str(p["id"]).trim_prefix("npc_").is_valid_int():
			if _create_npc(c,p,return_rng,false,{"reason":"RETURN_AFTER_BAN","inputs":{"ban_expired":expiry}}):
				var created: Array=aliases_for(c,str(p["id"]))
				p["_ac_return_account"]=str(created.back()["id"])
				p["_ac_return_expiry"]=expiry
	if day % 7 == 0:
		var anti = load("res://scripts/faceit_anticheat.gd")
		AccountMarket.refresh(c,day,func(p): return LinkConsent.public_identity(p) or anti.protected_identity(p))
	if day % 7 != 0 or s["npc"].size() >= NPC_LIMIT:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 95319 + 711
	# One registration opportunity per week, at most. No randomly assigned owner.
	var candidates: Array = []
	for p in _candidates(c):
		var id := str(p["id"])
		if int(c.get("faceit_moderation",{}).get("bans",{}).get(id,0))>day or int(p.get("_ac_banned_until",0))>day: continue
		if not Registration.can_pay(c,id): continue
		var motive := AltPolicy.registration(c,p,day)
		if motive.is_empty(): continue
		var existing := aliases_for(c,id).filter(func(row): return not bool(row.get("darknet_contract",false)) and not row.has("retired_day"))
		# An account already owned normally satisfies the motive. Only a genuine
		# incompatible friend rank can justify a second voluntary registration.
		if not existing.is_empty():
			if motive.get("reason","")!="FRIENDS": continue
			var partner := owner(c,str(motive.get("friend","")))
			if partner.is_empty() or existing.any(func(row): return absi(int(row.get("elo",650))-int(partner.get("elo",650)))<=450): continue
		candidates.append({"person":p,"motive":motive})
	candidates.sort_custom(func(a,b): return float(a["motive"]["score"])>float(b["motive"]["score"]) if float(a["motive"]["score"])!=float(b["motive"]["score"]) else str(a["person"]["id"])<str(b["person"]["id"]))
	for option in candidates:
		if _create_npc(c,option["person"],rng,false,option["motive"]): break

static func npc_profile(c: Dictionary, id: String) -> Dictionary:
	var record := alias_record(c, id)
	if record.is_empty():
		return {}
	var p := owner(c, id)
	if p.is_empty():
		return {}
	var view := p.duplicate()
	view.erase("_npc_account_intents")
	view.erase("link_identity")
	# Party cards prefer faceit_name over name. An alt must never inherit
	# the name or registration date of its holder's primary account.
	view.erase("faceit_name")
	view.erase("faceit_account_created")
	LinkConsent.strip_account_consent(view)
	# The physical owner supplies ability and condition; the selected account
	# supplies all public FACEIT counters and social data, including aliases.
	for key in ACCOUNT_KEYS:
		view.erase(key)
	for key in ["faceit_account_payload","faceit_result_totals","faceit_detailed_stats","faceit_account_uid","faceit_avatar_seed","faceit_avatar_choice","faceit_avatar_portrait"]:
		view.erase(key)
	var payload: Dictionary=record.get("faceit_account_payload",{})
	for key in ACCOUNT_KEYS:
		if payload.has(key): view[key]=payload[key]
		if record.has(key): view[key]=record[key]
	for key in ["faceit_account_payload","faceit_result_totals","faceit_detailed_stats","account_uid","avatar_seed","avatar_choice","avatar_portrait"]:
		if record.has(key): view[key]=record[key]
	for key in ["id", "name", "elo", "matches", "history"]:
		view[key] = record[key]
	view["account_created"] = record["created"]
	view["is_alias"] = true
	view["account_buyer"] = false
	if bool(record.get("darknet_contract",false)):
		var service = load("res://scripts/darknet_service.gd")
		var active: Dictionary=c.get("darknet_service",{}).get("npc_active",{}).get(str(p["id"]),{})
		if active.is_empty() or active.get("slot")!=id: return {}
		# A reused alias slot is not the account promised by a saved contract.
		if record.get("owner")!=p["id"] or record.has("retired_day"): return {}
		if active.has("executor") and active["executor"]!=p["id"]: return {}
		if active.has("uid") and active["uid"]!=record.get("account_uid",id): return {}
		var day := int(c.get("day",1))
		var moderation = load("res://scripts/faceit_moderation.gd")
		if day>int(active["deadline"]) or service.worker_tier(c,p)=="T1" or moderation.banned(c,str(p["id"]),day) or moderation.banned(c,str(active["client"]),day): return {}
		if int(active.get("ready_day",0))>0: return {}
		if not service.Policy.is_boost(active): return {}
		var helper:=str(active.get("helper",""))
		if not helper.is_empty():
			if not service._partner_valid(c,active) or moderation.banned(c,helper,day) or moderation.banned(c,str(active.get("helper_account",helper)),day) or service.worker_tier(c,owner(c,helper))=="T1": return {}
			view["darknet_duo_partner"]=str(active.get("helper_account",helper))
	return view

static func primary_profile(p: Dictionary) -> Dictionary:
	if not p.has("faceit_name"): return p
	var view:=p.duplicate()
	view["name"]=p["faceit_name"]
	return view

static func npc_profiles(c: Dictionary) -> Array:
	var result: Array = []
	for id in state(c)["npc"]:
		var p := npc_profile(c, str(id))
		if not p.is_empty() and not p.has("retired_day"):
			result.append(p)
	return result

static func aliases_by_owner(c: Dictionary) -> Dictionary:
	var out := {}
	for a in state(c)["npc"].values():
		var id := str(a["owner"])
		if not out.has(id):
			out[id] = []
		out[id].append(a)
	return out

const _EMPTY_JOBS: Dictionary={}

static func background_profile(c: Dictionary, p: Dictionary, day: int, by_owner: Dictionary, minute: int=-1) -> Dictionary:
	# Existing paid contracts finish through the existing settlement path; ordinary
	# public identities never select an alternate account.
	var services: Dictionary=c.get("darknet_service",_EMPTY_JOBS)
	var id:=str(p["id"])
	var contract: Dictionary=services.get("npc_active",_EMPTY_JOBS).get(id,_EMPTY_JOBS)
	var helper_lead:=str(services.get("npc_helpers",_EMPTY_JOBS).get(id,""))
	# No alternative or job can change the selected slot. Keep name
	# projection and the account restriction identical for public profiles.
	if contract.is_empty() and helper_lead.is_empty() and not by_owner.has(p["id"]):
		return primary_profile(p) if not bool(p.get("faceit_no_account",false)) else {}
	# Shared contract/day validation for both timed and abstract matchmaking.
	var paid_work:=false
	if not contract.is_empty() or not helper_lead.is_empty():
		var work=load("res://scripts/darknet_work_history.gd")
		paid_work=bool(work.wants_work(c,id,day,minute))
	if not contract.is_empty() and paid_work:
		var loan := npc_profile(c,str(contract["slot"]))
		if not loan.is_empty(): return loan
	if not helper_lead.is_empty() and paid_work:
		var pair: Dictionary=services.get("npc_active",{}).get(helper_lead,{})
		var slot:=str(pair.get("helper_account",p["id"]))
		if slot!=id:
			var record: Dictionary=state(c)["npc"].get(slot,{})
			if owner_id(slot)==id and record.get("owner")==id and not bool(record.get("locked",false)) and not bool(record.get("darknet_contract",false)) and not record.has("retired_day"):
				return npc_profile(c,slot)
		elif not bool(p.get("faceit_no_account",false)) and not bool(p.get("locked",false)):
			return primary_profile(p)
		# An invalid helper slot cannot select somebody else's account.
		# Fall through to the ordinary personal account selection.
	if LinkConsent.public_identity(p):
		return primary_profile(p) if not bool(p.get("faceit_no_account",false)) else {}
	var alternatives: Array = by_owner.get(p["id"], [])
	# Loan/locked accounts remain unavailable even if a stale save has lost
	# the associated contract index.
	if not alternatives.is_empty():
		alternatives=alternatives.filter(func(row):return not bool(row.get("darknet_contract",false)) and not bool(row.get("locked",false)) and not row.has("retired_day"))
	if alternatives.is_empty():
		return primary_profile(p) if not bool(p.get("faceit_no_account",false)) else {}
	var intent := daily_alt_intent(c,p,day,alternatives)
	var selected := str(intent.get("account",p["id"]))
	if selected==str(p["id"]):
		return primary_profile(p) if not bool(p.get("faceit_no_account",false)) else {}
	var profile := npc_profile(c,selected)
	if not profile.is_empty():
		var role := str(intent.get("role",""))
		if role in AltPolicy.ROLES and intent.get("reason","")=="EXPERIMENT":
			# A different preferred role, not a skill bonus or forced allocation.
			profile["preferred_role"]=role
	return profile

# Persist one decision per person/date. Repeated queue refreshes and save/load
# cannot reroll the account. Keep a few days for ongoing rooms crossing midnight.
static func daily_alt_intent(c: Dictionary,p: Dictionary,day: int,alternatives: Array) -> Dictionary:
	if LinkConsent.public_identity(p):
		return {"day":day,"account":str(p["id"]),"reason":"PRIMARY","role":"","inputs":{}}
	var diary: Dictionary=p.get("_npc_account_intents",{}) if p.get("_npc_account_intents",{}) is Dictionary else {}
	var key := str(day)
	var cached: Variant=diary.get(key,{})
	if cached is Dictionary and not cached.is_empty():
		var selected := str(cached.get("account",""))
		if selected==str(p["id"]) and not bool(p.get("faceit_no_account",false)): return cached
		if alternatives.any(func(row): return str(row.get("id",""))==selected and not bool(row.get("darknet_contract",false)) and not row.has("retired_day")): return cached
	var intent := AltPolicy.choose(c,p,alternatives,day)
	# A plan does not itself disclose anything; settlement checks real teammates.
	diary[key]=intent
	for old in diary.keys():
		if not str(old).is_valid_int() or int(old)<day-4: diary.erase(old)
	p["_npc_account_intents"]=diary
	return intent

# Private metadata belongs to the frozen lobby, never to the public scoreboard.
# Explicit invitations and rematches keep the requested account; only ordinary
# autonomous queue decisions carry the psychological intent.
static func freeze_alt_motives(c: Dictionary,lobby: Dictionary,day: int,teams: Array,rematch: bool = false) -> void:
	var frozen := {}
	for team in teams:
		for profile in team:
			var id := str(profile.get("id",""))
			if not id.begins_with("npc_alt_"): continue
			var record := alias_record(c,id)
			var person := owner(c,id)
			if record.is_empty() or person.is_empty(): continue
			var intent: Dictionary=person.get("_npc_account_intents",{}).get(str(day),{})
			var motive := {}
			if bool(record.get("darknet_contract",false)):
				motive={"reason":"BOOST_CONTRACT","day":day}
			elif rematch:
				motive={"reason":"REMATCH","day":day}
			elif id in lobby.get("party_ids",[]):
				motive={"reason":"PARTY_INVITATION","day":day}
			elif str(intent.get("account",""))==id:
				motive=intent.duplicate(true)
			else:
				motive={"reason":"UNRECORDED","day":day}
			motive["owner"]=str(person["id"])
			frozen[id]=motive
	lobby["_npc_alt_motives"]=frozen

# Write only after real settlement. Old saves/rooms never acquire fabricated
# motives; the account's match history and ELO remain the authoritative ledger.
static func record_alt_usage(person: Dictionary,record: Dictionary,entry: Dictionary,lobby: Dictionary = {},background: bool = false,c: Dictionary={}) -> void:
	var id := str(record.get("id",""))
	if id==str(person.get("id","")) or not id.begins_with("npc_alt_"): return
	var day := int(entry.get("day",1))
	if day<1 or bool(entry.get("generated_history",false)): return
	var match_id := str(entry.get("profile_match_id",""))
	if match_id.is_empty() or match_id=="0": return
	var usage: Dictionary=record.get("alt_usage",{}) if record.get("alt_usage",{}) is Dictionary else {}
	var events: Array=usage.get("events",[]) if usage.get("events",[]) is Array else []
	if events.any(func(e): return str(e.get("match_id",""))==match_id): return
	var motive: Dictionary=lobby.get("_npc_alt_motives",{}).get(id,{})
	if motive.is_empty() and background:
		var intent: Dictionary=person.get("_npc_account_intents",{}).get(str(day),{})
		if str(intent.get("account",""))==id: motive=intent
	var reason := "BOOST_CONTRACT" if bool(record.get("darknet_contract",false)) else str(motive.get("reason","UNRECORDED"))
	if not motive.is_empty() and str(motive.get("owner",person["id"]))!=str(person["id"]): reason="UNRECORDED"
	events.append({"match_id":match_id,"day":day,"owner":str(person["id"]),"reason":reason,"inputs":motive.get("inputs",{}).duplicate(true),"role":str(motive.get("role",""))})
	while events.size()>64: events.pop_front()
	var totals: Dictionary=usage.get("totals",{}) if usage.get("totals",{}) is Dictionary else {}
	totals[reason]=int(totals.get(reason,0))+1
	usage["events"]=events
	usage["totals"]=totals
	record["alt_usage"]=usage
	if reason=="FRIENDS" and not c.is_empty() and not bool(record.get("darknet_contract",false)):
		LinkConsent.consider_alt_disclosure(c,person,motive,day,lobby)

# Only a successful private ASK discloses a past reason. Identity evidence by
# itself does not reveal the NPC's private mood or the account's future intent.
static func disclosed_alt_motive(record: Dictionary) -> Dictionary:
	var events: Array=record.get("alt_usage",{}).get("events",[])
	for i in range(events.size()-1,-1,-1):
		var e: Dictionary=events[i]
		if str(e.get("owner",""))!=str(record.get("owner","")): continue
		if str(e.get("reason","")) in ["UNRECORDED",""]: return {}
		return {"reason":str(e["reason"]),"day":int(e["day"]),"kind":"USE"}
	var origin: Dictionary=record.get("alt_origin",{})
	if str(origin.get("owner",""))!=str(record.get("owner","")): return {}
	var reason := str(origin.get("reason",""))
	if reason in ["","HISTORICAL_IMPORT","UNRECORDED"]: return {}
	return {"reason":reason,"day":int(origin.get("day",1)),"kind":"CREATE"}

static func alt_motive_label(reason: String,ru: bool) -> String:
	var labels := {"TILT":["Серия поражений и тильт","Losing streak and tilt"],"PROTECT_ELO":["Желание сохранить рейтинг основы","Protecting main-account rating"],"FRIENDS":["Желание поиграть с друзьями другого рейтинга","Playing with friends of a different rank"],"EXPERIMENT":["Освоение другой роли","Experimenting with another role"],"RELAX":["Игра без давления результата","Playing without ranking pressure"],"ANONYMITY":["Желание остаться анонимным","Seeking anonymity"],"RETURN_AFTER_BAN":["Возвращение после окончания бана","Returning after a completed suspension"],"ONLY_ACCOUNT":["Нет доступной основы","No available main account"],"PARTY_INVITATION":["Приглашение в группу","Party invitation"],"REMATCH":["Повторный матч на том же аккаунте","Rematch on the same account"],"BOOST_CONTRACT":["Рабочий заказ","Contract work"]}
	return str(labels.get(reason,["Причина неизвестна","Unknown reason"])[0 if ru else 1])

# Cheap necessary conditions, shared with callers that can avoid scanning history.
static func suspicion_eligible(p: Dictionary) -> bool:
	return p.get("id", "you") != "you" and int(p.get("elo", 0)) <= 1800 and int(p.get("matches", 0)) <= 100

static func suspected(p: Dictionary, recent: Dictionary) -> bool:
	# Observable signal, including talented legitimate newcomers; not an identity claim.
	return suspicion_eligible(p) and int(recent.get("count", 0)) >= 5 and float(recent.get("kd", 0.0)) >= 1.35 and float(recent.get("rating", -1.0)) >= 1.20

const INVESTIGATION_METHODS := ["HISTORY", "STYLE", "CONTACTS", "ASK"]
const CLUE_LABELS := {"HISTORY": "Recent results and account activity", "STYLE": "Role and play-style similarities", "CONTACTS": "Shared competitive contacts", "ASK": "Private conversation"}

static func investigation(c: Dictionary, id: String) -> Dictionary:
	var social: Dictionary = c.get("faceit_social", {})
	var investigations: Dictionary = social.get("account_investigations", {}) if social.get("account_investigations", {}) is Dictionary else {}
	social["account_investigations"] = investigations
	c["faceit_social"] = social
	if not investigations.get(id) is Dictionary:
		investigations[id] = {}
	var info: Dictionary = investigations[id]
	var defaults := {"last_day": -100, "attempts": 0, "revealed": "", "reply": "", "confidence": 0, "clues": {}, "candidates": [], "log": [], "last_method": "", "findings": {}}
	for key in defaults:
		if not info.has(key) or not Schema.compatible(info[key], defaults[key]):
			info[key] = defaults[key]
	if not str(info["revealed"]).is_empty():
		info["confidence"] = 100
	return info

static func encountered(c: Dictionary, id: String) -> bool:
	var social: Dictionary = c.get("faceit_social", {})
	return int(social.get("shared_matches", {}).get(id, {}).get("played", 0)) > 0 or int(social.get("rivals", {}).get(id, {}).get("played", 0)) > 0

static func can_investigate(c: Dictionary, id: String, method: String) -> bool:
	var social: Dictionary = c.get("faceit_social", {})
	var player_blocked: Variant = social.get("blocked",[])
	if id == "you" or not encountered(c, id) or not method in INVESTIGATION_METHODS:
		return false
	if player_blocked is Array and (id in player_blocked or owner_id(id) in player_blocked):
		return false
	var target: Dictionary = alias_record(c,id) if id.begins_with("npc_alt_") else owner(c,id)
	var target_payload: Variant = target.get("faceit_account_payload",{})
	var target_social: Variant = target_payload.get("faceit_social",target.get("faceit_social",{})) if target_payload is Dictionary else target.get("faceit_social",{})
	if target_social is Dictionary:
		var target_blocked: Variant = target_social.get("blocked",[])
		var target_muted: Variant = target_social.get("muted",[])
		if target_blocked is Array and ("you" in target_blocked or owner_id("you") in target_blocked):
			return false
		if target_muted is Array and ("you" in target_muted or owner_id("you") in target_muted):
			return false
	var known_friends: Array = social.get("friends",[]).duplicate() if social.get("friends",[]) is Array else []
	var player_muted: Variant = social.get("muted",[])
	var muted_by_player: bool = player_muted is Array and (id in player_muted or owner_id(id) in player_muted)
	var team_friends: Variant = social.get("team_friends",[])
	if team_friends is Array:
		for friend_id in team_friends:
			if not known_friends.has(friend_id):
				known_friends.append(friend_id)
	if method in ["ASK", "CONTACTS"] and (not id in known_friends or muted_by_player):
		return false
	var info := investigation(c, id)
	# A trusted contact can be asked about a past decision even after their
	# identity was established indirectly. The same daily limit applies.
	return int(c.get("day", 1)) > int(info["last_day"]) and (str(info["revealed"]).is_empty() or method=="ASK")

# A shortlist deliberately contains plausible unrelated players. It is not proof.
static func _shortlist(c: Dictionary, id: String, rng: RandomNumberGenerator) -> Array:
	var record := alias_record(c, id)
	var person := owner(c, id)
	if person.is_empty():
		return []
	var candidates: Array = []
	for p in c.get("faceit_players", []):
		if p["id"] == person["id"] or p["id"] == id or int(p["elo"]) < 1500:
			continue
		if str(p.get("preferred_role", "")) == str(person.get("preferred_role", "")) and absf(float(p["skill"]) - float(person["skill"])) <= 14.0:
			candidates.append(str(p["id"]))
	var result: Array = []
	if not record.is_empty():
		result.append(str(record["owner"]))
	while result.size() < 3 and not candidates.is_empty():
		result.append(candidates.pop_at(rng.randi_range(0, candidates.size() - 1)))
	result.sort()
	return result

static func _finding(c: Dictionary, id: String, method: String) -> String:
	var p := npc_profile(c, id)
	if p.is_empty():
		p = owner(c, id)
	var history: Array = p.get("history", [])
	var kills := 0
	var deaths := 0
	for row in history:
		kills += int(row.get("kills", 0))
		deaths += int(row.get("deaths", 0))
	match method:
		"HISTORY":
			return "%d ELO · %d matches · %.2f K/D" % [int(p.get("elo", 650)), int(p.get("matches", 0)), float(kills) / maxf(1.0, deaths)]
		"STYLE":
			return "%s · %.0f OVR" % [str(p.get("preferred_role", "")), float(p.get("skill", 0))]
		"CONTACTS":
			var count := 0
			var social: Dictionary = c.get("faceit_social",{})
			var friends: Array = social.get("friends",[]).duplicate() if social.get("friends",[]) is Array else []
			var team_friends: Variant = social.get("team_friends",[])
			if team_friends is Array:
				for friend_id in team_friends:
					if not friends.has(friend_id):
						friends.append(friend_id)
			for contact in p.get("career_life", {}).get("relations", {}):
				if contact in friends:
					count += 1
			return str(count)
	return ""

static func investigate_method(c: Dictionary, id: String, method: String) -> bool:
	if not can_investigate(c, id, method):
		return false
	var social: Dictionary = c["faceit_social"]
	var info := investigation(c, id)
	var day := int(c.get("day", 1))
	info["last_day"] = day
	info["last_method"] = method
	info["attempts"] = int(info["attempts"]) + 1
	var record := alias_record(c, id)
	var trust := int(social.get("bonds", {}).get(id, {}).get("trust", 40))
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s:%s:%d:%d:%s" % [active_id(c), id, day, int(info["attempts"]), method]).hash()
	var confidence := int(info["confidence"])
	var reply := "NO_MATCH"
	if method == "ASK":
		var already_known := not str(info["revealed"]).is_empty()
		var chance := clampf(0.08 + float(trust) * 0.006 + float(confidence) * 0.002, 0.08, 0.76)
		if not record.is_empty() and rng.randf() < chance:
			info["revealed"] = record["owner"]
			var disclosure := disclosed_alt_motive(record)
			if not disclosure.is_empty(): info["disclosed_alt_motive"]=disclosure
			reply = ("MOTIVE_UNKNOWN" if disclosure.is_empty() else "MOTIVE_DISCLOSED") if already_known else "MAIN_DISCLOSED"
		else:
			reply = "MOTIVE_REFUSED" if already_known else (["REFUSED", "EVASIVE", "NOT_MY_ALT"][rng.randi_range(0, 2)] if not record.is_empty() else "NOT_MY_ALT")
	else:
		var chance := {"HISTORY": 0.72, "STYLE": 0.58, "CONTACTS": 0.48}
		var found := rng.randf() < float(chance[method]) if not record.is_empty() else rng.randf() < 0.12
		if found:
			var clues: Dictionary = info["clues"]
			var previous := int(clues.get(method, 0))
			var gain := 24 if previous == 0 else (12 if previous == 1 else 4)
			clues[method] = previous + 1
			info["findings"][method] = _finding(c, id, method)
			confidence = mini(95 if not record.is_empty() else 35, confidence + gain)
			reply = "CLUE_FOUND"
			if method in ["STYLE", "CONTACTS"] and info["candidates"].is_empty():
				info["candidates"] = _shortlist(c, id, rng)
			if not record.is_empty() and clues.size() >= 2 and confidence >= 65 and rng.randf() < 0.40:
				info["revealed"] = record["owner"]
				reply = "MAIN_FOUND"
	if not str(info["revealed"]).is_empty():
		confidence = 100
		info["candidates"] = [info["revealed"]]
	info["confidence"] = confidence
	info["reply"] = reply
	var log: Array = info["log"]
	log.push_front({"day": day, "method": method, "reply": reply, "confidence": confidence})
	while log.size() > 12:
		log.pop_back()
	return true

static func investigate(c: Dictionary, id: String, direct: bool) -> bool:
	return investigate_method(c, id, "ASK" if direct else "HISTORY")
