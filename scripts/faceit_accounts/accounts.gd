extends "res://scripts/faceit_accounts/common.gd"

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
	accounts["own"] = copy_slots(original["own"]) if can_stage(c,persist) else original["own"].duplicate(true)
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
