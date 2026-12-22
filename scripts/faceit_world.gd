extends RefCounted
const SimBatch = preload("res://scripts/simulation_batches.gd")
const CombatInputSnapshot = preload("res://scripts/match_input_snapshot.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const LinkIdentity = preload("res://scripts/identity_link.gd")
const LinkProfileStatus = preload("res://scripts/link_profile_status.gd")
const MatchIdentity = preload("res://scripts/identity_match_session.gd")
const BackgroundIdentity = preload("res://scripts/identity_background_settlement.gd")
const BackgroundContract = preload("res://scripts/identity_background_contract.gd")
const BackgroundReceipt = preload("res://scripts/identity_background_receipt.gd")
const IdentityCheckpoint = preload("res://scripts/identity_checkpoint.gd")
const RankedPolicy = preload("res://scripts/ranked_search_policy.gd")
const LiveBand = preload("res://scripts/ranked_live_band.gd")
const RankedGrief = preload("res://scripts/ranked_grief.gd")
const Special = preload("res://scripts/special_npc.gd")
const CSMeta = preload("res://scripts/cs_meta.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const RankedContacts = preload("res://scripts/faceit_npc_contacts.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const LFG = preload("res://scripts/underground_lfg.gd")
const RatingModel = preload("res://scripts/match_rating.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const RecentStats = preload("res://scripts/faceit_recent_stats.gd")
const Respect = preload("res://scripts/player_respect.gd")
const Followers = preload("res://scripts/faceit_followers.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")

const Batch = preload("res://scripts/npc_match_batch.gd")
const Prehistory = preload("res://scripts/world_prehistory.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Headshots = preload("res://scripts/match_performance.gd")

const GameData = preload("res://scripts/game_data.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Roles = preload("res://scripts/role_system.gd")
const Life = preload("res://scripts/living_world.gd")
const Generations = preload("res://scripts/npc_generations.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const AntiCheat = preload("res://scripts/faceit_anticheat.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const RosterLookup = preload("res://scripts/roster_lookup.gd")
const BASE_POPULATION := Streamers.BASE_POPULATION
const POPULATION := Streamers.TOTAL
const PRE_EXPANSION_POPULATION := 1155
const FLOOR := 400
const PARTY_LIMIT := Rules.PARTY_LIMIT
const ACCOUNT_BUYER_CHANCE := 0.015
const ACCOUNT_BUYER_COUNT := 12
const ACCOUNT_BUYER_MIN_ELO := 2600
const ACCOUNT_BUYER_MAX_GAP := 400
const ACCOUNT_BUYER_LABEL := "Potential account buyer"
const SQUAD_NAMES := []
const COUNTRIES := ["EU"]
const PREFIXES := ["ash", "neo", "drift", "zero", "pixel", "koi", "sable", "nox", "vex", "volt", "flux", "mako", "lynx", "echo", "rime", "kaze", "sol", "mori", "aero", "shade", "nova", "wisp", "byte", "rune", "coil", "sora", "nori", "frost", "kilo", "raze", "haze", "kairo", "juno", "taro", "orbit", "dusk", "luma", "ace", "onyx", "quill"]
const SUFFIXES := ["x", "z", "iq", "e", "1", "7", "9", "en", "ix", "o", "a", "er", "zz", "v", "k", "ik", "s", "y", "u", "n", "ex", "on", "is", "io", "ax", "99", "17"]

# Original identities have permanent catalog slots; successors retain their
# explicit slot. Old cached worlds may have moved the late-debut NPC to the tail.
static func population_slot(row: Dictionary) -> int:
	if bool(row.get("public_return_extra_v1",false)):
		var extra_slot: Variant=row.get("population_slot",-1)
		return int(extra_slot) if (extra_slot is int or extra_slot is float) and is_finite(float(extra_slot)) else -1
	var canonical := Streamers.seed_slot(str(row.get("id","")))
	if canonical>=0: return canonical
	var slot: Variant=row.get("population_slot",-1)
	return int(slot) if (slot is int or slot is float) and is_finite(float(slot)) else -1

static func roster_complete(players: Array, career: Dictionary = {}) -> bool:
	if players.size()<POPULATION: return false
	var ids: Dictionary={}
	# Unique IDs make position equivalence enough: the old reordered array
	# could equal its input only if every slot already matched its index.
	# Exact tail placement also proves the original extra-row count.
	for slot in range(players.size()):
		var row: Variant=players[slot]
		if not row is Dictionary: return false
		var raw_id: Variant=row.get("id","")
		if not raw_id is String: return _roster_complete_legacy(players,career)
		var id: String=raw_id
		if id.is_empty() or id=="you" or ids.has(id): return false
		var extra:=bool(row.get("public_return_extra_v1",false))
		if extra!=(slot>=POPULATION): return false
		if extra or id!=Streamers.seed_identity(slot):
			if population_slot(row)!=slot: return false
		if Generations.retired(career,id) or not row.has("name") or not row.has("elo") or not row.has("skill") or not row.has("matches") or not row.get("history",[]) is Array:
			return false
		ids[id]=true
	return true

# Old imports may coerce a non-string ID. Keep that exact check and leave
# the original ordering/repair helper untouched for migration.
static func _roster_complete_legacy(players: Array,career: Dictionary) -> bool:
	var extras := players.filter(func(row): return row is Dictionary and bool(row.get("public_return_extra_v1",false)))
	if players.size()!=POPULATION+extras.size(): return false
	var ordered := _ordered_prefix(players,career)
	if ordered.is_empty() or ordered!=players: return false
	# Extra identities must form a contiguous tail; they cannot hide a
	# missing base catalog slot. Successors retain the extra-slot marker.
	for i in range(players.size()):
		if bool(players[i].get("public_return_extra_v1",false))!=(i>=POPULATION): return false
	return true

static func _ordered_prefix(players: Array, career: Dictionary) -> Array:
	if players.is_empty(): return []
	var slots := {}
	var ids := {}
	for row in players:
		if not row is Dictionary: return []
		var id := str(row.get("id",""))
		var slot := population_slot(row)
		if id.is_empty() or id=="you" or ids.has(id) or slot<0 or slot>=players.size() or slots.has(slot) or Generations.retired(career,id) or not row.has("name") or not row.has("elo") or not row.has("skill") or not row.has("matches") or not row.get("history",[]) is Array:
			return []
		slots[slot]=row
		ids[id]=true
	var ordered: Array=[]
	for i in range(players.size()):
		if not slots.has(i): return []
		ordered.append(slots[i])
	return ordered

# Repair old unordered worlds containing generations that inherited an array
# index from the buggy template. Prioritize permanent IDs, then valid saved
# successors; never discard an active identity because another row claims its
# slot. Archived original identities tell us which seed slots are vacant.
static func _recover_saved_slots(players: Array, career: Dictionary) -> Dictionary:
	var slots := {}
	var seen := {}
	var successors: Array=[]
	var displaced: Array=[]
	var recovery: Dictionary=career.get("recovery_archive",{}) if career.get("recovery_archive",{}) is Dictionary else {}
	for row in players:
		if not row is Dictionary: continue
		var id := str(row.get("id",""))
		if id.is_empty() or id=="you" or Generations.retired(career,id): continue
		if seen.has(id):
			recovery["npc_duplicate/"+id]=row.duplicate(true)
			continue
		seen[id]=true
		var canonical := Streamers.seed_slot(id)
		if canonical>=0:
			slots[canonical]=row
		else:
			successors.append(row)
	for row in successors:
		var slot := population_slot(row)
		if slot>=0 and slot<POPULATION and not slots.has(slot):
			slots[slot]=row
		else:
			displaced.append(row)
	# If multiple successors have stale indexes, preserve their exact progress
	# while assigning available slots deterministically. Prefer retired seeds.
	var vacant: Array[int]=[]
	for i in range(POPULATION):
		if not slots.has(i) and Generations.retired(career,Streamers.seed_identity(i)): vacant.append(i)
	for i in range(POPULATION):
		if not slots.has(i) and not Generations.retired(career,Streamers.seed_identity(i)): vacant.append(i)
	for row in displaced:
		var id := str(row["id"])
		if vacant.is_empty():
			recovery["npc_unplaced/"+id]=row.duplicate(true)
			continue
		var slot: int=vacant.pop_front()
		row["population_slot"]=slot
		slots[slot]=row
	if not recovery.is_empty(): career["recovery_archive"]=recovery
	return slots

static func ensure_world(career: Dictionary, progress: Callable = Callable(), generate_legacy_history: bool = true) -> void:
	Attributes.ensure(career, "you")
	Form.ensure(career,"you")
	Roles.player_data(career)
	var players: Array = career.get("faceit_players", []) if career.get("faceit_players", []) is Array else []
	# Returned public identities occupy extra slots without replacing successors.
	var extra_rows: Array=players.filter(func(row): return row is Dictionary and bool(row.get("public_return_extra_v1",false)))
	var expected_size := POPULATION+extra_rows.size()
	# Reorder old template saves without recreating NPC records.
	if not bool(career.get("population_schema_v4",false)) or players.size()!=expected_size:
		var ordered := _ordered_prefix(players,career)
		if not ordered.is_empty():
			players=ordered
			career["faceit_players"]=players
	# Append catalog additions to any intact historical prefix.
	if extra_rows.is_empty() and players.size() >= BASE_POPULATION and players.size() < POPULATION:
		var old_size := players.size()
		if not _ordered_prefix(players,career).is_empty():
			career["faceit_players"] = players
			for slot in range(old_size,POPULATION):
				var added := Generations.newcomer(career,slot,int(career.get("day",1))) if Generations.retired(career,Streamers.identity(slot)) else _streamer(career,slot)
				LinkConnections.initialize_npc(added)
				players.append(added)
				if not bool(added.get("cs2_media_guest_v1",false)) and (Special.is_identity(str(added["id"])) or Streamers.roster_profile(str(added["id"])).has("legend_stats") or (slot>=PRE_EXPANSION_POPULATION and (str(added["id"])==Streamers.seed_identity(slot) or Streamers.seed_identity(slot)==Streamers.REMOVED_MEDIA_ID))):
					var account_state := Accounts.state(career)
					account_state["minted_elo"]=int(account_state.get("minted_elo",0))+int(added["elo"])
				Chronicle.observe(added,int(career.get("day",1)),true)
			career["streamer_expansion_v1"] = true
			career["roster_expansion_v1"] = true
	var intact := players.size() == expected_size
	if intact and (not extra_rows.is_empty() or not bool(career.get("population_schema_v4", false))):
		intact=roster_complete(players,career)
	if intact:
		_migrate_streamer_metadata(career)
		if not bool(career.get("athlete_category_v1",false)):
			for p in players:
				if str(p.get("id","")) in ["npc_900151","npc_900152","npc_900153","npc_900154"]:
					p["npc_category"]="ATHLETE"
			career["athlete_category_v1"]=true
		career["population_schema_v3"] = true
		career["population_schema_v4"] = true
		if not bool(career.get("world_fields_checked_v4", false)):
			for p in players:
				Attributes.ensure(p)
				Roles.init_profile(p)
				Form.ensure(p)
				p["history"] = Schema.dictionary_rows(p.get("history", []))
			career["world_fields_checked_v4"] = true
		if str(players[0].get("country", "")) != "EU" or not bool(career.get("single_region_migrated", false)):
			for p in players:
				p["country"] = "EU"
			career["single_region_migrated"] = true
		if not bool(career.get("attributes_migrated", false)):
			for p in players:
				Attributes.ensure(p)
				Roles.init_profile(p)
			career["attributes_migrated"] = true
		if not bool(career.get("condition_migrated",false)):
			for p in players:
				Form.ensure(p)
			career["condition_migrated"] = true
		if not bool(career.get("nickname_pack_v3",false)):
			var old_database := not bool(career.get("nickname_pack_v2",false))
			Nicknames.migrate(career)
			if old_database:
				if career.get("living_world",{}) is Dictionary:
					career["living_world"].erase("startup_schema_v3")
				if career.get("club_market",{}) is Dictionary:
					career["club_market"].erase("startup_schema_v2")
		Nicknames.migrate_similar(career)
		Life.ensure(career)
		if not bool(career.get("talent_balance_v4", false)):
			for p in players:
				var development := Attributes.ensure(p)
				Roles.init_profile(p)
				p["career_life"]["talent"] = Attributes.talent_rate(development)
			career["talent_balance_v4"] = true
		if not bool(career.get("age_model_migrated", false)):
			for p in players:
				Attributes.sync_age(p, int(career.get("day", 1)), false)
				p["career_life"]["birth_day"] = p["development"]["birth_day"]
			career["age_model_migrated"] = true
		if not bool(career.get("athlete_talent_v1",false)):
			for p in players:
				if str(p.get("id","")) in ["npc_900151","npc_900152","npc_900153","npc_900154"]:
					var development := Attributes.ensure(p)
					p["career_life"]["talent"] = Attributes.talent_rate(development)
					if p.get("reference_stats") is Dictionary:
						p["reference_stats"]["talent"] = "TALENT"
			career["athlete_talent_v1"] = true
		_migrate_reference_ages(career)
		_migrate_pro_distribution(career)
		if not bool(career.get("signature_progress_migrated_v1",false)):
			for p in players:
				if Nicknames.GENIUSES.has(str(p["id"])): Attributes.ensure(p)
			career["signature_progress_migrated_v1"]=true
		_repair_initial_roles(career)
		_rebalance_existing(career)
		_seed_account_buyers(career, false)
		Accounts.ensure_npcs(career)
		if not bool(career.get("link_npc_connections_v1",false)):
			for person in players: LinkConnections.initialize_npc(person)
			career["link_npc_connections_v1"]=true
		if not bool(career.get("link_public_roles_v2",false)):
			for person in players: LinkConnections.initialize_npc(person)
			career["link_public_roles_v2"]=true
		if not bool(career.get("link_npc_identity_v1",false)):
			for person in players: LinkIdentity.initialize_npc(person)
			career["link_npc_identity_v1"]=true
		if not bool(career.get("link_pro_roster_connections_v2",false)):
			LinkConnections.sync_pro_connections(career)
			career["link_pro_roster_connections_v1"]=true
			career["link_pro_roster_connections_v2"]=true
		# Remove the retired catalog entry before any return-to-play migration.
		Generations.remove_catalog_media(career,int(career.get("day",1)))
		# Repair old saves before the world clock starts, retaining all original IDs.
		if not bool(career.get("public_npc_primary_v1",false)):
			Generations.restore_public_careers(career,int(career.get("day",1)))
			Generations.archive_public_aliases(career,int(career.get("day",1)))
			LinkConnections.sync_pro_connections(career)
			career["public_npc_primary_v1"]=true
		if not bool(career.get("casual_retirement_migration_v3",false)):
			Generations.restore_public_careers(career,int(career.get("day",1)))
			LinkConnections.sync_pro_connections(career)
			career["casual_retirement_migration_v2"]=true
			career["casual_retirement_migration_v3"]=true

		if not bool(career.get("pro_age_limit_v1",false)):
			Generations.enforce_pro_age_limit(career,int(career.get("day",1)))
			career["pro_age_limit_v1"]=true
		AntiCheat.initialize(career)
		_calibrate_malr1ne(career)
		_migrate_npc_sleep(career)
		if not bool(career.get("chronicle_v1",false)):
			for p in players: Chronicle.observe(p,int(career.get("day",1)),true)
			career["chronicle_v1"] = true
		return
	if progress.is_valid():
		progress.call("population", 0, 0, 0)
	# Recreate missing records only; retain the valid saved identities and histories.
	var previous := _recover_saved_slots(players.filter(func(row): return not (row is Dictionary and bool(row.get("public_return_extra_v1",false)))),career)
	var returned_ids := {}
	for extra in extra_rows:
		returned_ids[str(extra.get("id",""))]=true
	var rng := RandomNumberGenerator.new()
	rng.seed = 702613
	var names: Array[String] = []
	var pro_tiers := {}
	for division in GameData.scene_rosters():
		for team in division["teams"]:
			for nickname in team["players"]:
				pro_tiers[str(nickname)] = str(division["tier"])
	for i in range(BASE_POPULATION):
		names.append(Nicknames.for_index(i))
	# During partial recovery the roster is published in two passes: earlier
	# births are not yet visible in the first, saved tail rows in the second.
	# Reserve both without adding placeholder players or persisting an index.
	var recovery := {"ids":{}, "names":{}}
	for row in previous.values()+extra_rows:
		recovery["ids"][str(row.get("id",""))] = true
		for key in ["name","faceit_name"]:
			if row.has(key): recovery["names"][str(row[key]).to_lower()] = true
	for i in range(BASE_POPULATION):
		if not previous.has(i): recovery["names"][names[i].to_lower()] = true
	var generated: Array = []
	var ratings := Balance.initial_ratings(names, pro_tiers, rng)
	for i in range(BASE_POPULATION):
		var elo := int(ratings[i])
		var raw_skill := Balance.baseline_skill(elo) + rng.randf_range(-6.0, 6.0)
		var kind := Attributes.talent_class("npc_%04d" % i)
		var skill := clampf(raw_skill, 15.0, float({"ORDINARY":82.0,"PROMISING":87.0,"TALENT":92.0,"PRODIGY":94.0}.get(kind,82.0)))
		var player := {"id": "npc_%04d" % i, "name": names[i], "country": COUNTRIES[rng.randi_range(0, COUNTRIES.size() - 1)], "elo": elo, "skill": skill, "matches": 0, "history": []}
		var old: Dictionary = previous.get(i, {})
		if old.is_empty() and (Generations.retired(career,str(player["id"])) or returned_ids.has(str(player["id"]))):
			generated.append(Generations.newcomer(career, i, int(career.get("day", 1)), recovery))
			continue
		if not old.is_empty():
			for key in old:
				if key == "history" and not old[key] is Array:
					continue
				if key in ["elo", "skill", "matches"] and not (old[key] is int or old[key] is float):
					continue
				if key == "name" and (not old[key] is String or str(old[key]).is_empty()):
					continue
				player[key] = old[key]
		player["country"] = "EU"
		player["population_slot"] = i
		if old.is_empty() and not previous.is_empty():
			player["npc_category"]=Nicknames.CATEGORIES[i] if i<Nicknames.CATEGORIES.size() else "FACEIT"
			if player["npc_category"] in ["PRO","COMPETITIVE","VETERAN","STREAMER"]:
				player["public_handle"]=names[i]
		Attributes.ensure(player)
		Roles.init_profile(player)
		Form.ensure(player)
		if old.is_empty() and i>=4:
			Balance.seed_profile(player)
		generated.append(player)
	# Publish the base first so nickname collision checks see every existing player.
	career["faceit_players"] = generated
	for slot in range(BASE_POPULATION,POPULATION):
		var old: Dictionary = previous.get(slot,{})
		if not old.is_empty():
			generated.append(old)
		elif Generations.retired(career,Streamers.identity(slot)) or returned_ids.has(Streamers.identity(slot)):
			generated.append(Generations.newcomer(career,slot,int(career.get("day",1)),recovery))
		else:
			generated.append(_streamer(career,slot,recovery))
	# A later catalog expansion can shift the tail, but must never erase it.
	var used_ids := {}
	for row in generated: used_ids[str(row.get("id",""))]=true
	for extra in extra_rows:
		var extra_id := str(extra.get("id",""))
		if extra_id.is_empty() or used_ids.has(extra_id) or Generations.retired(career,extra_id): continue
		extra["population_slot"]=generated.size()
		generated.append(extra)
		used_ids[extra_id]=true
	career["streamer_expansion_v1"] = true
	career["roster_expansion_v1"] = true
	career["population_schema_v3"] = true
	career["population_schema_v4"] = true
	career["world_fields_checked_v4"] = true
	career["attributes_migrated"] = true
	career["condition_migrated"] = true
	career["single_region_migrated"] = true
	if not previous.is_empty():
		if career.get("living_world", {}) is Dictionary:
			career.get("living_world", {}).erase("startup_schema_v2")
			career.get("living_world", {}).erase("startup_schema_v3")
		if career.get("club_market", {}) is Dictionary:
			career.get("club_market", {}).erase("startup_schema_v2")
	# Do not rename migrated identities merely because a slot was missing.
	if previous.is_empty(): career["nickname_pack_v3"] = false
	Nicknames.migrate(career)
	Nicknames.migrate_similar(career)
	_migrate_streamer_metadata(career)
	Life.ensure(career)
	career["talent_balance_v4"] = true
	career["age_model_migrated"] = true
	_migrate_reference_ages(career)
	_migrate_pro_distribution(career)
	var fresh_world := previous.is_empty() and int(career.get("day", 1)) == 1 and int(career.get("matches", 0)) == 0 and not bool(career.get("account_buyers_initialized", false))
	if progress.is_valid():
		progress.call("accounts", 0, 0, 0)
	if fresh_world:
		career["elo_balance_v2"] = true
	else:
		_rebalance_existing(career)
	_repair_initial_roles(career)
	_seed_account_buyers(career, fresh_world)
	Accounts.ensure_npcs(career)
	# Roles, actual club rosters and account UIDs are available only now.
	for person in career["faceit_players"]: LinkConnections.initialize_npc(person)
	career["link_npc_connections_v1"]=true
	career["link_public_roles_v2"]=true
	LinkConnections.sync_pro_connections(career)
	career["link_pro_roster_connections_v2"]=true
	Generations.remove_catalog_media(career,int(career.get("day",1)))
	_calibrate_malr1ne(career)
	if fresh_world and generate_legacy_history:
		Prehistory.generate(career, progress)
		Respect.refresh_ladder(career)
	_migrate_npc_sleep(career)
	for p in career["faceit_players"]: Chronicle.observe(p,int(career.get("day",1)),true)
	career["chronicle_v1"] = true
	Generations.restore_public_careers(career,int(career.get("day",1)))
	LinkConnections.sync_pro_connections(career)
	career["casual_retirement_migration_v2"]=true
	career["casual_retirement_migration_v3"]=true
	Generations.enforce_pro_age_limit(career,int(career.get("day",1)))
	career["pro_age_limit_v1"]=true
	AntiCheat.initialize(career)

# Apply after rating seeding. Adjust the active person's current skills once,
# not the player's account, historical snapshots or the other Dota profiles.
static func _calibrate_malr1ne(career: Dictionary) -> void:
	var id := "npc_900442"
	var person := RosterLookup.active(career.get("faceit_players", []), id)
	if person.is_empty() or person.is_read_only() or bool(person.get("is_alias", false)):
		return
	var current: Variant = person.get("development")
	if not current is Dictionary or bool(current.get("malr1ne_skills_v1", false)):
		return
	var reference := Streamers.roster_profile(id)
	if reference.get("name") != "Malr1ne" or reference.get("occupation") != "DOTA_PRO":
		return
	# A renamed FACEIT account is not proof of identity. Prefer the public handle.
	if str(person.get("public_handle", person.get("name", ""))) != "Malr1ne" or live_ids(career).has(id):
		return
	var attrs: Variant = current.get("attributes")
	if not attrs is Dictionary or current.is_read_only() or attrs.is_read_only():
		return
	# Validate and prepare all ten values before touching the live profile.
	var adjusted: Dictionary = attrs.duplicate()
	for key in Attributes.MECHANICS + Attributes.MENTAL:
		var value: Variant = attrs.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or float(value) < 0.0 or float(value) > 100.0:
			return
		adjusted[key] = snappedf(float(value) * 0.90, 0.001)
	var updated: Dictionary = current.duplicate()
	updated["attributes"] = adjusted
	person["development"] = updated
	person["skill"] = Attributes.overall(updated)
	updated["malr1ne_skills_v1"] = true

# Backfill metadata for media NPCs saved before performer schedules were persisted.
# V2 also catches later catalog additions such as Dora when an older save has
# already completed the original one-time migration. Earned progress is untouched.
static func _migrate_streamer_metadata(c: Dictionary) -> void:
	_migrate_dota_metadata(c)
	if bool(c.get("streamer_metadata_v2",false)):
		return
	for p in c.get("faceit_players",[]):
		if not p is Dictionary:
			continue
		var source := Streamers.roster_profile(str(p.get("id","")))
		if source.is_empty() or str(source.get("category","FACEIT"))=="FACEIT":
			continue
		var reference: Variant=p.get("reference_stats",{})
		if reference is Dictionary:
			reference.erase("media_dialogue")
			reference.erase("life_preferences")
		var occupation := str(source.get("occupation",""))
		if occupation.is_empty():
			continue
		if str(p.get("npc_occupation",""))!=occupation:
			p["npc_occupation"]=occupation
		for language in ["ru","en"]:
			var field: String = "npc_occupation_label_" + str(language)
			var source_key: String = "occupation_label_" + str(language)
			if str(p.get(field,"")).is_empty() and not str(source.get(source_key,"")).is_empty():
				p[field]=str(source[source_key])
		var schedule := str(source.get("schedule_profile","SCREEN"))
		if str(p.get("performer_schedule_profile",""))!=schedule:
			p["performer_schedule_profile"]=schedule
		var defaults: Variant=source.get("life_preferences",{})
		if defaults is Dictionary and not defaults.is_empty():
			var raw: Variant=p.get("life_preferences",{})
			var preferences: Dictionary=raw.duplicate(true) if raw is Dictionary else {}
			var changed := not raw is Dictionary
			for key in defaults:
				var value: Variant=preferences.get(key,null)
				if not (value is int or value is float) or not is_finite(float(value)):
					preferences[key]=defaults[key]
					changed=true
			if changed:
				p["life_preferences"]=preferences
				p.erase("life_rhythm_v2")
	c["streamer_metadata_v1"]=true
	c["streamer_metadata_v2"]=true

# Versioned migration: update the profession of existing physical Dota
# identities, not their CS role, rating, history, skills or account ownership.
static func _migrate_dota_metadata(c: Dictionary) -> void:
	if bool(c.get("dota_occupation_v1",false)): return
	var people: Array = []
	if c.get("faceit_players",[]) is Array:
		people.append_array(c.get("faceit_players",[]))
	var generations: Dictionary=c.get("npc_generations",{}) if c.get("npc_generations",{}) is Dictionary else {}
	var retired: Variant=generations.get("retired",{})
	if retired is Dictionary: people.append_array(retired.values())
	for p in people:
		if not p is Dictionary or bool(p.get("is_alias",false)): continue
		var source:=Streamers.roster_profile(str(p.get("id","")))
		if not str(source.get("occupation","")) in ["DOTA_PRO","DOTA_STREAMER"]: continue
		p["npc_occupation"]=source["occupation"]
		p["npc_occupation_label_ru"]=source["occupation_label_ru"]
		p["npc_occupation_label_en"]=source["occupation_label_en"]
		p["performer_schedule_profile"]=source["schedule_profile"]
		var reference: Variant=p.get("reference_stats",{})
		if reference is Dictionary and not reference.is_empty():
			for key in ["occupation","occupation_label_ru","occupation_label_en","schedule_profile"]:
				reference[key]=source[key]
	c["dota_occupation_v1"]=true

static func _repair_initial_roles(c: Dictionary) -> void:
	if not bool(c.get("reference_roles_v3",false)):
		var corrected := 0
		var checked := 0
		for p in c.get("faceit_players",[]):
			if not p is Dictionary: continue
			checked += 1
			if Roles.audit_legacy_profile(p): corrected+=1
		c["reference_roles_v2"]=true
		c["reference_roles_v3"]=true
		c["reference_roles_v3_checked"]=checked
		c["reference_roles_v3_repaired"]=corrected
		c["reference_roles_repaired"]=int(c.get("reference_roles_repaired",0))+corrected
	if bool(c.get("reference_roles_v5",false)):
		_migrate_reference_elo(c)
		return
	var candidates: Array = []
	var active: Array = c.get("faceit_players",[]) if c.get("faceit_players",[]) is Array else []
	candidates.append_array(active)
	var generations: Dictionary = c.get("npc_generations",{}) if c.get("npc_generations",{}) is Dictionary else {}
	for archive_name in ["retired","retired_aliases"]:
		var archived: Dictionary = generations.get(archive_name,{}) if generations.get(archive_name,{}) is Dictionary else {}
		for archived_profile in archived.values():
			candidates.append(archived_profile)
	var seen := {}
	var checked_v4 := 0
	var corrected_v4 := 0
	var upgraded_v4 := 0
	for p in candidates:
		if not p is Dictionary: continue
		var id := str(p.get("id",""))
		if id.is_empty() or seen.has(id): continue
		seen[id] = true
		checked_v4 += 1
		if Attributes.apply_reference_profile_upgrade(p):
			upgraded_v4 += 1
			var life: Dictionary = p.get("career_life",{}) if p.get("career_life",{}) is Dictionary else {}
			if not life.is_empty():
				life["talent"] = Attributes.talent_rate(p["development"])
		if Roles.sync_reference_role(p):
			corrected_v4 += 1
	c["reference_roles_v4"] = true
	c["reference_roles_v4_checked"] = checked_v4
	c["reference_roles_v4_corrected"] = corrected_v4
	c["reference_profiles_v1_upgraded"] = upgraded_v4
	c["reference_roles_repaired"] = int(c.get("reference_roles_repaired",0))+corrected_v4
	# V5 replays the versioned profile upgrade for saves that already completed V4.
	# This keeps canonical real-player roles/stats in sync without resetting earned history.
	c["reference_roles_v5"] = true
	_migrate_reference_elo(c)

static func _migrate_reference_elo(c: Dictionary) -> void:
	if bool(c.get("reference_elo_v2",false)):
		return
	var candidates: Array = []
	var active: Array = c.get("faceit_players",[]) if c.get("faceit_players",[]) is Array else []
	candidates.append_array(active)
	var generations: Dictionary = c.get("npc_generations",{}) if c.get("npc_generations",{}) is Dictionary else {}
	for archive_name in ["retired","retired_aliases"]:
		var archived: Dictionary = generations.get(archive_name,{}) if generations.get(archive_name,{}) is Dictionary else {}
		for archived_profile in archived.values():
			candidates.append(archived_profile)
	var seen := {}
	var checked := 0
	var updated := 0
	for p in candidates:
		if not p is Dictionary: continue
		var id := str(p.get("id",""))
		if id.is_empty() or seen.has(id) or id.begins_with("npc_alt_"): continue
		seen[id] = true
		var reference: Dictionary = Nicknames.REAL_PROFILES.get(id,{})
		var target_elo := int(reference.get("seed_elo",0))
		if target_elo<=0: continue
		checked += 1
		var old_elo := int(p.get("elo",target_elo))
		var calibrated_elo := maxi(old_elo,target_elo)
		var life: Variant = p.get("career_life",{})
		if life is Dictionary and not life.is_empty():
			life["peak_elo"] = maxi(int(life.get("peak_elo",old_elo)),target_elo)
			p["career_life"] = life
		if calibrated_elo!=old_elo:
			var delta := calibrated_elo-old_elo
			p["elo"] = calibrated_elo
			updated += 1
			# Preserve the NPC's earned current-season Elo change after calibration.
			var season: Variant = c.get("faceit_season",{})
			if season is Dictionary:
				var npc_start: Variant = season.get("npc_start",{})
				if npc_start is Dictionary and npc_start.has(id):
					var start_value: Variant = npc_start[id]
					if start_value is int or start_value is float:
						npc_start[id] = int(start_value)+delta
						season["npc_start"] = npc_start
						c["faceit_season"] = season
		p["elo_calibrated_v2"] = true
	c["reference_elo_v1"] = true
	c["reference_elo_v2"] = true
	c["reference_elo_v2_checked"] = checked
	c["reference_elo_v2_updated"] = updated

# One-time eager migration also covers NPCs who never open a profile or
# participate in a match. Only scene XP fields are changed.
static func _migrate_pro_distribution(c: Dictionary) -> void:
	if int(c.get("pro_distribution_version",0))==Attributes.ProGame.DISTRIBUTION_VERSION: return
	for p in c.get("faceit_players",[]):
		var data: Dictionary=p.get("development",{})
		if data.is_empty(): data=Attributes.ensure(p)
		Attributes.ProGame.ensure(p,data)
	var retired: Dictionary=c.get("npc_generations",{}).get("retired",{})
	for p in retired.values():
		if not p is Dictionary: continue
		var data: Dictionary=p.get("development",{})
		if not data.is_empty(): Attributes.ProGame.ensure(p,data)
	c["pro_distribution_version"]=Attributes.ProGame.DISTRIBUTION_VERSION

# Real public birthdays are independent of nickname changes or slot reuse.
static func _migrate_reference_ages(c: Dictionary) -> void:
	if bool(c.get("real_birthdays_v2",false)):
		return
	var day := int(c.get("day",1))
	for p in c.get("faceit_players",[]):
		var data := Attributes.ensure(p)
		if data.has("birth_reference_v1"):
			Attributes.sync_age(p,day,false)
			p["career_life"]["birth_day"] = data["birth_day"]
	for p in c.get("npc_generations",{}).get("retired",{}).values():
		if p is Dictionary:
			var data := Attributes.ensure(p)
			if data.has("birth_reference_v1"):
				Attributes.sync_age(p,int(p.get("retired_day",day)),false)
	c["real_birthdays_v2"] = true

# Repair old accumulated exhaustion once, without changing ratings, matches,
# form, attributes, or the human player. Ordinary new worlds need no repair.
static func _migrate_npc_sleep(c: Dictionary) -> void:
	if bool(c.get("npc_sleep_v1",false)):
		return
	var day := int(c.get("day",1))
	for p in c.get("faceit_players",[]):
		var condition := Form.ensure(p)
		if not condition.has("last_npc_sleep_day") and float(condition["fatigue"])>=65.0:
			Form.npc_sleep(p,day)
	c["npc_sleep_v1"] = true

# The added public identities occupy dedicated slots and use disjoint IDs
# from the monotonically allocated youth generation IDs.
static func _streamer(c: Dictionary, slot: int, recovery: Dictionary = {}) -> Dictionary:
	var id := Streamers.identity(slot)
	# Keep the permanent catalog slot but give it a new procedural identity.
	if id==Streamers.REMOVED_MEDIA_ID: return Generations.newcomer(c,slot,int(c.get("day",1)),recovery)
	var source := Streamers.roster_profile(id)
	var candidate := str(source["name"])
	var display := candidate
	var suffix := 1
	while recovery.get("names",{}).has(display.to_lower()) or not Accounts.valid_name(c,display):
		display = candidate.left(15)+"_"+str(suffix)
		suffix += 1
	var day := int(c.get("day",1))
	var category := str(source.get("category","STREAMER"))
	var p := {"id":id,"population_slot":slot,"name":display,"npc_category":category,"streamer_pack":category=="STREAMER","country":"EU","elo":int(source["seed_elo"]),"skill":float(source["base"]),"matches":0,"history":[],"day":day,"preferred_role":source["role"]}
	var media_guest := bool(source.get("cs2_media_guest_v1",false))
	if media_guest:
		# Same physical streamer activities, but no invented ranked account.
		p["cs2_media_guest_v1"]=true
		p["faceit_no_account"]=true
		# New media entrants begin at live debut, never in the AIM prehistory.
		if bool(source.get("cs2_media_live_debut_v1",false)): p["cs2_media_live_debut_v1"]=true
	if bool(source.get("account_buyer",false)): p["account_buyer"]=true
	if source.has("occupation"): p["npc_occupation"]=str(source["occupation"])
	if source.has("occupation_label_ru"): p["npc_occupation_label_ru"]=str(source["occupation_label_ru"])
	if source.has("occupation_label_en"): p["npc_occupation_label_en"]=str(source["occupation_label_en"])
	if source.has("schedule_profile"): p["performer_schedule_profile"]=str(source["schedule_profile"])
	if source.has("life_preferences") and source["life_preferences"] is Dictionary: p["life_preferences"]=source["life_preferences"].duplicate(true)
	if source.has("rival_targets") and source["rival_targets"] is Array: p["rival_targets"]=source["rival_targets"].duplicate()
	if category!="FACEIT":
		p["public_handle"]=candidate
		var reference := source.duplicate(true)
		reference.erase("ru")
		reference.erase("en")
		# Keep long authored dialogue and life preferences in the static catalog
		# and live profile rather than duplicating them into every match snapshot.
		reference.erase("media_dialogue")
		reference.erase("life_preferences")
		reference.erase("rival_targets")
		reference.erase("preserve_seed_elo")
		p["reference_stats"]=reference
	if slot>=Streamers.LEGACY_TOTAL:
		p["extra_roster"]=true
	var development := Attributes.ensure(p)
	if source.has("age") and not development.has("birth_reference_v1"):
		development["birth_day"]=day-roundi(float(source["age"])*Attributes.YEAR_DAYS)-90
		if category!="FACEIT":
			development["birth_reference_quality"]="UNVERIFIED AGE"
		Attributes._refresh_age(development,day,false,true)
	Roles.init_profile(p)
	Form.ensure(p)
	# Establish the arc origin before the first age sync, including late imports.
	if Special.is_identity(id): p["special_npc_joined_day"]=day
	Life._init_player(p,day)
	if media_guest:
		# Zero is internal to the unranked identity, never an account rating.
		p["elo_calibrated_v2"]=true
	elif Special.is_identity(id):
		# Fresh account, never an administrative Elo boost.
		p["elo"]=Special.START_ELO
		p["elo_calibrated_v2"]=true
		p["career_life"]["peak_elo"]=Special.START_ELO
	else:
		Balance.seed_profile(p)
		if bool(p.get("account_buyer",false)) or bool(source.get("preserve_seed_elo",false)):
			# Explicit public Elo snapshots and intentional account-buyer profiles
			# retain their configured starting rating; match results still move it normally.
			p["elo"]=int(source.get("seed_elo",p["elo"]))
			p["career_life"]["peak_elo"]=p["elo"]
	if slot>=PRE_EXPANSION_POPULATION: p["elo_calibrated_v2"]=true
	if not media_guest and Rules.season_period(day)>1 and not Special.is_identity(id) and not bool(p.get("account_buyer",false)) and not bool(source.get("preserve_seed_elo",false)):
		p["elo"] = Rules.reset_elo(int(p["elo"]))
		p["career_life"]["peak_elo"] = p["elo"]
	p.erase("day")
	return p

# One-time NPC recalibration. An administrative adjustment is not a match
# result and must not count towards seasonal gains. Active rooms are frozen.
static func _rebalance_existing(c: Dictionary) -> void:
	if bool(c.get("elo_balance_v2",false)):
		return
	var busy := live_ids(c)
	var accounts := Accounts.state(c)
	var own: Array = [c]
	for id in accounts["own"]:
		if str(id)!=str(accounts["active"]):
			own.append(accounts["own"][id]["data"])
	var pending := false
	var reset := Rules.season_period(int(c.get("day",1)))>1
	var net := 0
	var changed := 0
	for p in c.get("faceit_players",[]):
		if bool(p.get("elo_calibrated_v2",false)):
			continue
		var id := str(p["id"])
		if busy.has(id):
			pending = true
			continue
		var old := int(p["elo"])
		var next := Balance.legacy_rating(p,reset)
		var delta := next-old
		p["elo_calibrated_v2"] = true
		if delta==0:
			continue
		p["elo"] = next
		p["elo_calibration"] = {"day":int(c.get("day",1)),"before":old,"after":next}
		var life: Dictionary = p.get("career_life",{})
		if not life.is_empty():
			life["peak_elo"] = maxi(int(life.get("peak_elo",old)),next)
		for account in own:
			var season: Dictionary = account.get("faceit_season",{})
			var baseline: Dictionary = season.get("npc_start",{})
			if baseline.has(id):
				baseline[id] = int(baseline[id])+delta
		net += delta
		changed += 1
	var report: Dictionary = c.get("elo_calibration_v2",{})
	report["net"] = int(report.get("net",0))+net
	report["changed"] = int(report.get("changed",0))+changed
	c["elo_calibration_v2"] = report
	c["elo_balance_v2"] = not pending

# Seed once per save. Never rewrite historical match records in a migrated career.
static func _seed_account_buyers(career: Dictionary, fresh: bool) -> void:
	if bool(career.get("account_buyers_initialized", false)):
		return
	var social := Rules.social(career)
	var protected: Array = social["friends"].duplicate()
	protected.append_array(social.get("shared_matches", {}).keys())
	protected.append_array(social.get("relationships", {}).keys())
	protected.append_array(social.get("blocked", []))
	protected.append_array(live_ids(career))
	var candidates: Array = []
	for p in career["faceit_players"]:
		var life: Dictionary = p.get("career_life", {})
		if p.has("public_handle") or bool(p.get("streamer_pack",false)) or protected.has(p["id"]) or not str(life.get("club", "")).is_empty() or not str(life.get("mix", "")).is_empty() or not life.get("offer", {}).is_empty():
			continue
		# A bought account already occupies a high-Elo slot. Do not inflate
		# the population or rewrite the rating of an existing save.
		if fresh:
			if int(p["elo"]) >= 1800:
				candidates.append(p)
		elif int(p["elo"]) >= ACCOUNT_BUYER_MIN_ELO and float(p["skill"]) <= 49.0:
			var recent := stats(p)
			if int(recent["count"]) >= 10 and float(recent["kd"]) <= 0.78 and (float(recent["adr"]) < 0.0 or float(recent["adr"]) <= 70.0):
				candidates.append(p)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["skill"]) < float(b["skill"]) if float(a["skill"]) != float(b["skill"]) else str(a["id"]) < str(b["id"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 749128
	for i in range(mini(ACCOUNT_BUYER_COUNT, candidates.size())):
		var p: Dictionary = candidates[i]
		p["account_buyer"] = true
		if fresh:
			# Intentional rare fictional account-buyer exception. Only the
			# account rating is high; actual attributes are low.
			if int(p["elo"]) < 2800:
				p["elo"] = 2800 + rng.randi_range(0, 199)
			p["career_life"]["peak_elo"] = int(p["elo"])
			p["skill"] = rng.randf_range(28.0, 43.0)
			p.erase("development")
			p.erase("role_skills")
			Attributes.ensure(p)
			Roles.init_profile(p)
			p["career_life"]["birth_day"] = p["development"]["birth_day"]
	career["account_buyers_initialized"] = true

# Presentation uses observable results, never the hidden purchased-account
# flag. The internal matchmaking predicate retains its original criteria.
static func public_rating_anomaly(p: Dictionary,recent: Dictionary={}) -> bool:
	if int(p.get("elo",0))<ACCOUNT_BUYER_MIN_ELO: return false
	var sample := stats(p) if recent.is_empty() else recent
	return int(sample.get("count",0))>=10 and float(sample.get("kd",0.0))<=0.80 and (float(sample.get("adr",-1.0))<0.0 or float(sample["adr"])<=70.0)

static func potential_account_buyer(p: Dictionary, recent: Dictionary = {}) -> bool:
	return bool(p.get("account_buyer",false)) and public_rating_anomaly(p,recent)

static func rare_account_buyer_roll(rng: RandomNumberGenerator) -> bool:
	return rng.randf() < ACCOUNT_BUYER_CHANCE

static func player_profile(career: Dictionary) -> Dictionary:
	var roles := Roles.player_data(career)
	var development := Attributes.ensure(career, "you")
	return {"condition": Form.ensure(career,"you"), "dynamic_career": career.get("dynamic_career",{}), "ranked_psychology":career.get("ranked_psychology",{}), "development": development, "preferred_role": roles["preferred_role"], "role_skills": roles["role_skills"], "role_matches": roles["role_matches"], "id": "you", "name": Accounts.nickname(career), "account_id": Accounts.active_id(career), "country": Rules.social(career)["country"], "elo": int(career.get("elo", 650)), "skill": float(career.get("skill", 34.0)), "matches": int(career.get("matches", 0)), "history": career.get("faceit_history", [])}

static func ladder(career: Dictionary) -> Array:
	var entries: Array = career.get("faceit_players", []).filter(func(p):return not bool(p.get("faceit_no_account",false))).map(func(p):return Accounts.primary_profile(p))
	if Accounts.has_account(career):
		entries.append(player_profile(career))
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["elo"]) == int(b["elo"]):
			return str(a["id"]) < str(b["id"])
		return int(a["elo"]) > int(b["elo"]))
	return entries

static func account_entries(career: Dictionary) -> Array:
	# Preserve roster order without a separate filtered array.
	var entries: Array=[]
	for p in career.get("faceit_players",[]):
		if not bool(p.get("faceit_no_account",false)):
			entries.append(Accounts.primary_profile(p))
	if Accounts.has_account(career):
		entries.append(player_profile(career))
	entries.append_array(Accounts.npc_profiles(career))
	return entries

static func account_ladder(career: Dictionary) -> Array:
	var entries := account_entries(career)
	entries.sort_custom(RosterLookup.precedes)
	return entries

# One profile rank is an order statistic, not a full sorted leaderboard.
static func account_rank(career: Dictionary, id: String) -> int:
	var target := profile(career,id)
	if target.is_empty(): return 0
	var elo := int(target["elo"])
	var entries: Array = career.get("faceit_players",[]).filter(func(p):return not bool(p.get("faceit_no_account",false)))
	if Accounts.has_account(career):
		entries.append(player_profile(career))
	entries.append_array(Accounts.npc_profiles(career))
	return account_rank_in(entries,id,elo)

# A profile that also draws the comparison already has these exact accounts.
# Count rather than use the first index: preserve the legacy duplicate-ID rule.
static func account_rank_in(entries: Array, id: String, elo: int) -> int:
	var found := false
	var rank := 1
	for p in entries:
		var other := str(p["id"])
		if other==id:
			found = true
		elif int(p["elo"])>elo or (int(p["elo"])==elo and other<id):
			rank+=1
	return rank if found else 0

# Do not convert an incomplete legacy row to a zero-death match.

static func stats(profile: Dictionary,period: String = "all",include_split: bool = false) -> Dictionary:
	return RecentStats.stats(profile,period,include_split)

static func squad(career: Dictionary) -> Array:
	return career.get("faceit_players", []).slice(0, 4)

static func average(team: Array) -> float:
	var total := 0.0
	for p in team:
		total += float(p["elo"])
	return total / maxf(1.0, team.size())

static func expected(ours: float, theirs: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (theirs - ours) / 400.0))

static func reward(ours: float, theirs: float, won: bool, mixed: bool = false) -> int:
	# Mixed-rank friend sessions use a smaller, symmetric rating stake.
	var k := 20 if mixed else 50
	var gain := clampi(roundi(float(k) * (1.0 - expected(ours, theirs))), 1, k-1)
	return gain if won else gain - k

# Shared lobby assembly for queued human, planner and LIVE anchors. A fixed
# party is simply an accepted party; no special selection weight for "you".
# Shared autonomous anchors: actual queued owners, complete LFG/paid pairs,
# oldest group first. A group has the age of its youngest member. Neither
# rating nor a lifestyle label can jump the line.
static func explicit_ranked_owners(groups: Array) -> Dictionary:
	var owners := {}
	for group in groups:
		for person in group: owners[Accounts.owner_id(str(person["id"]))]=true
	return owners

static func ranked_paid_pairs(career: Dictionary,candidates: Array,duo_loans: Array,now: int,explicit_owners: Dictionary = {}) -> Array:
	if duo_loans.is_empty(): return []
	var entries:=Queue.entries_of(career)
	var locked:=LFG.locked(career)
	var result: Array=[]
	var used_owners: Dictionary={}
	for group in DarknetDuo.pairs(duo_loans+candidates):
		var valid:=true
		var owners: Dictionary={}
		for p in group:
			var owner:=Accounts.owner_id(str(p["id"]))
			var row: Dictionary=entries.get(owner,{})
			if owner.is_empty() or owners.has(owner) or used_owners.has(owner) or explicit_owners.has(owner) or locked.has(owner) or row.is_empty() or int(row.get("since",now+1))>now or int(row.get("until",0))<=now:
				valid=false
				break
			owners[owner]=true
		if valid:
			result.append(group)
			used_owners.merge(owners)
	result.sort_custom(func(a,b):
		var sa:=Queue.group_since(entries,a,now)
		var sb:=Queue.group_since(entries,b,now)
		return sa<sb if sa!=sb else str(a[0]["id"])<str(b[0]["id"]))
	return result

static func ranked_anchors(career: Dictionary, candidates: Array, duo_loans: Array, now: int, explicit_groups: Array = [], entry_view: Variant = null) -> Array:
	var entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
	var locked := LFG.locked(career)
	var ready: Dictionary = {}
	var explicit_owners := explicit_ranked_owners(explicit_groups)
	var paid_pairs:=ranked_paid_pairs(career,candidates,duo_loans,now,explicit_owners)
	var paid_owners: Dictionary = {}
	for group in paid_pairs:
		for p in group: paid_owners[Accounts.owner_id(str(p["id"]))]=true
	for group in LFG.ready_groups(career,candidates,now):
		if group.any(func(p):
			var owner := Accounts.owner_id(str(p["id"]))
			return paid_owners.has(owner) or explicit_owners.has(owner)): continue
		for p in group: ready[str(p["id"])]=group
	var fixed_groups: Array = paid_pairs+explicit_groups
	for p in candidates:
		var id := str(p["id"])
		var owner := Accounts.owner_id(id)
		if paid_owners.has(owner) or explicit_owners.has(owner): continue
		if ready.has(id):
			var group: Array = ready[id]
			if str(group[0]["id"])==id: fixed_groups.append(group)
		elif not locked.has(owner):
			fixed_groups.append([p])
	var out: Array = []
	for group in fixed_groups:
		var valid := true
		var ids: Array[String] = []
		# Same youngest-member rule as Queue.group_since. Each owner and
		# queue row is already resolved here to validate the assignment.
		var since := -2147483648
		for p in group:
			var owner := Accounts.owner_id(str(p["id"]))
			var row: Dictionary = entries.get(owner,{})
			if row.is_empty() or int(row.get("until",0))<=now:
				valid=false
				break
			var joined := int(row.get("since",now+1))
			if joined>now or owner in ids:
				valid=false
				break
			ids.append(owner)
			since=maxi(since,joined)
		if not valid: continue
		var key := ""
		if ids.size()==1:
			key=ids[0]
		else:
			if ids.is_empty(): since=now
			ids.sort()
			key=",".join(PackedStringArray(ids))
		out.append({"fixed":group,"since":since,"key":key,"priority":RankedPolicy.priority_key(key,now)})
	out.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if int(a["since"])!=int(b["since"]): return int(a["since"])<int(b["since"])
		if int(a["priority"])!=int(b["priority"]): return int(a["priority"])<int(b["priority"])
		return str(a["key"])<str(b["key"]))
	return out

# Do not split a ready paid pair to fill an unrelated lobby. Registered LFG
# groups are protected separately by assemble_ranked and Queue.invite.
static func ranked_candidate_pool(career: Dictionary, candidates: Array, duo_loans: Array, fixed: Array, center: float, radius: int, now: int, compatible_paid: Array=[], explicit_groups: Array=[], entry_view: Variant=null, minimum_slots: int=0) -> Array:
	var paid_pairs:=ranked_paid_pairs(career,candidates,duo_loans,now,explicit_ranked_owners(explicit_groups))
	var protected: Dictionary = {}
	var entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
	compatible_paid.clear()
	for group in paid_pairs:
		for p in group: protected[Accounts.owner_id(str(p["id"]))]=true
		if group.any(func(p):return p in fixed): continue
		if Queue.compatible_pool(entries,group,center,radius,now).size()==2:
			compatible_paid.append(group)
	# One ordered filter, not an intermediate array per anchor. Keep the
	# canonical sort (including tied Elo) before any party or seeded pick.
	var has_protected:=not protected.is_empty()
	var pool: Array=[]
	if SimBatch.enabled and not has_protected and candidates.size()>=10:
		var slots:=SimBatch.run(candidates,[SimBatch.MATCH,entries,fixed,center,radius,now,minimum_slots])
		if not slots.is_empty() and slots[0]==slots.size()-1:
			for i in range(1,slots.size()): pool.append(candidates[int(slots[i])])
			return pool
	for p in candidates:
		# Reject out-of-range candidates before account resolution and deep
		# profile equality. Keep the two-sided policy and original tie order.
		if absf(float(p["elo"])-center)>radius: continue
		if p in fixed or (has_protected and protected.has(Accounts.owner_id(str(p["id"])))): continue
		if Queue.compatible_candidate(entries,p,center,radius,now): pool.append(p)
	# A failed attempt cannot use a rare substitution as the tenth player.
	# Skip only the sort for a provably short pool. Keep full, ordered lists
	# for diagnostics and controller block checks, including old-save repairs.
	if pool.size()+2*compatible_paid.size()<minimum_slots: return pool
	RankedPolicy.order_candidates(pool,center)
	return pool

static var native_assembly:=OS.get_environment("NR_FACEIT_NATIVE_ASSEMBLY")!="0"

static func assemble_ranked(career: Dictionary, fixed: Array, pool: Array, picked: Array, candidates: Array, day: int, minute: int, rng: RandomNumberGenerator, wide: bool, queued_only: bool, paid_groups: Array=[], explicit_groups: Array=[], entry_view: Variant=null) -> Dictionary:
	if fixed.is_empty() or fixed.size()>5 or pool.size()+picked.size()+paid_groups.size()*2<10-fixed.size(): return {}
	# Use another whole paid pair only when ordinary candidates cannot fill
	# the room. Keep every pair on one side and never synthesize solo slots.
	var paid_allies: Array=[]
	var paid_enemies: Array=[]
	var paid_marks: Array=[]
	for group in paid_groups:
		if pool.size()+picked.size()+paid_allies.size()+paid_enemies.size()>=10-fixed.size(): break
		if group.size()!=2: continue
		if fixed.size()+paid_allies.size()+2<=5:
			paid_allies.append_array(group)
		elif paid_enemies.size()+2<=5:
			paid_enemies.append_array(group)
		else: break
		paid_marks.append(NPCParties.ids(group))
	var paid_count:=paid_allies.size()+paid_enemies.size()
	if pool.size()+picked.size()+paid_count<10-fixed.size(): return {}
	# Registered LFG duos are indivisible. Other NPC friend groups retain
	# their existing selection logic. Never silently fill with half a duo.
	var locked:=LFG.locked(career) if queued_only else {}
	var registered:=LFG.ready_groups(career,pool,Queue.stamp(day,minute)) if queued_only else []
	var explicit_owners := explicit_ranked_owners(explicit_groups)
	registered=registered.filter(func(group):
		return not group.any(func(person): return explicit_owners.has(Accounts.owner_id(str(person["id"])))))
	for group in explicit_groups:
		if group.size()>1:
			registered.append(group)
			for person in group: locked[Accounts.owner_id(str(person["id"]))]=true
	# Freeze the same candidate sequence before take() mutates pool.
	# form() is a read-only deterministic proposal builder; only evaluate it
	# if a party roll actually needs a non-LFG group. No RNG draw is moved.
	var group_candidates:=candidates
	if not locked.is_empty() or not explicit_owners.is_empty():
		group_candidates=candidates.filter(func(p):
			var owner := Accounts.owner_id(str(p["id"]))
			return not locked.has(owner) and not explicit_owners.has(owner))
	elif is_same(pool,candidates):
		group_candidates=candidates.duplicate()
	var groups: Array = []
	var groups_prepared := false
	var enemy_group: Array = []
	var ally_group: Array = []
	if rng.randf() < 0.75:
		var slots := mini(5-paid_enemies.size(),10-fixed.size()-picked.size()-paid_count)
		enemy_group = NPCParties.take(registered,pool,slots,rng)
		if enemy_group.is_empty() and slots>=2:
			groups=NPCParties.form(group_candidates,day,minute,career)
			groups_prepared=true
			enemy_group=NPCParties.take(groups,pool,slots,rng)
	if rng.randf() < 0.65:
		var slots := mini(5-fixed.size()-paid_allies.size(),10-fixed.size()-picked.size()-paid_count-enemy_group.size())
		ally_group = NPCParties.take(registered,pool,slots,rng)
		if ally_group.is_empty() and slots>=2:
			if not groups_prepared: groups=NPCParties.form(group_candidates,day,minute,career)
			ally_group=NPCParties.take(groups,pool,slots,rng)
	pool=pool.duplicate() if locked.is_empty() else pool.filter(func(p): return not locked.has(Accounts.owner_id(str(p["id"]))))
	if pool.size()+picked.size()+paid_count+ally_group.size()+enemy_group.size()<10-fixed.size(): return {}
	var party_groups: Array = []
	if fixed.size()>1:
		party_groups.append(NPCParties.ids(fixed))
	party_groups.append_array(paid_marks)
	for group in [ally_group,enemy_group]:
		if not group.is_empty():
			party_groups.append(NPCParties.ids(group))
	var waiting := Callable()
	if queued_only:
		var now := Queue.stamp(day,minute)
		var waiting_entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
		if SimBatch.enabled and native_assembly:
			var assembled:=SimBatch.assemble(pool,waiting_entries,now,fixed+paid_allies+ally_group,paid_enemies+enemy_group,picked,rng,wide)
			if not assembled.is_empty():
				return {"ours":assembled[0],"theirs":assembled[1],"party_groups":party_groups}
		waiting = func(id: String) -> int: return Queue.waiting_in(waiting_entries,id,now)
	# pick_index reads but never mutates its selected list. Preserve the
	# exact concatenation order without rebuilding the same prefix each draw.
	var slots_left:=10-fixed.size()-picked.size()-paid_count-ally_group.size()-enemy_group.size()
	if slots_left>0:
		var chosen: Array=fixed+paid_allies+paid_enemies+ally_group+enemy_group+picked
		# Nothing writes a candidate here; waiting only reads the queue. An
		# empty rivalry graph stays empty as rows move into this selection.
		var no_rivals:=slots_left>1 and RankedPolicy.has_no_rival_inputs(pool,chosen)
		for i in range(slots_left):
			var choice:=RankedPolicy.pick_index(pool,rng,waiting,chosen,no_rivals)
			picked.append(pool.pop_at(choice))
			chosen.append(picked.back())
	var teams := RankedPolicy.partition(fixed+paid_allies+ally_group,paid_enemies+enemy_group,picked,rng,wide,22.0 if queued_only else 35.0)
	if teams.is_empty(): return {}
	return {"ours":teams[0],"theirs":teams[1],"party_groups":party_groups}

static func make_lobby(career: Dictionary, party: Array, map_name: String, seed_value: int = -1, search_range: int = -1, queued_only: bool = false, extra_excluded: Array = [], diagnostics: Variant = null) -> Dictionary:
	ensure_world(career)
	if not Accounts.has_account(career) or Injuries.blocked(career,int(career.get("day",1))) or Moderation.banned(career, "you") or not Rules.queue_party_reason(career,party).is_empty():
		return {}
	var live := {}
	for id in live_ids(career)+extra_excluded+Queue.reserved(career): live[Accounts.owner_id(str(id))]=true
	for id in party:
		if Injuries.blocked(Accounts.owner(career,str(id)),int(career.get("day",1))) or Generations.retired(career, str(id)) or live.has(id) or live.has(Accounts.owner_id(str(id))) or Moderation.banned(career, str(id)) or (search_range >= 0 and not Rules.available(career,str(id),int(career.get("day",1)),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60)))):
			return {}
	var hour := Rules.queue_hour(career)
	var day := int(career.get("day", 1))
	var minute := int(career.get("calendar",{}).get("minute",hour*60))
	if queued_only:
		Queue.refresh(career,day,minute,live.keys(),party)
		# Distinct owners are a necessary lower bound for a real 5v5.
		# No full account ladder, role partition or random offer is useful
		# until at least this many actual queue entries exist.
		if Queue.count(career)<9-party.size(): return {}
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var table := account_ladder(career)
	var by_id := {}
	var ranks := {}
	for i in range(table.size()):
		var p: Dictionary = table[i]
		by_id[p["id"]] = p
		ranks[p["id"]] = i + 1
	var fixed: Array = [by_id["you"]]
	var used := {"you": true}
	for id in party:
		if fixed.size() >= PARTY_LIMIT + 1:
			break
		var owner := Accounts.owner_id(str(id))
		if not used.has(owner) and by_id.has(id) and not DarknetDuo.loan(by_id[id]) and not live.has(owner) and Rules.party_reason(career, str(id)).is_empty():
			fixed.append(by_id[id])
			used[owner] = true
	if fixed.size() != party.size()+1:
		return {}
	var center := average(fixed)
	var search_now := Queue.stamp(day,minute)
	if queued_only:
		var human: Dictionary = Queue.state(career)["human"]
		if human.get("phase","")=="SEARCHING":
			search_range=RankedPolicy.radius_at(center,int(human.get("since",search_now)),search_now)
			if search_range<0: return {}
	var candidates: Array = []
	var rare_candidates: Array = []
	var fixed_has_suspect := false
	for p in fixed:
		if potential_account_buyer(p):
			fixed_has_suspect = true
	var allow_rare := rare_account_buyer_roll(rng) and not fixed_has_suspect
	var queued_owners := Queue.entries_of(career) if queued_only else {}
	var compatible := 0
	var aliases := Accounts.aliases_by_owner(career)
	var selected_accounts := {}
	# The human search may use ordinary arrivals, but must not take half
	# of a ready autonomous paid pair. Evaluate only live contract workers,
	# independently of the human ELO radius; no full roster rescan.
	var paid_owners: Dictionary={}
	if queued_only:
		var loans: Array=[]
		var helpers: Array=[]
		for contract in career.get("darknet_service",{}).get("npc_active",{}).values():
			if not contract is Dictionary: continue
			var lead:=str(contract.get("executor",""))
			var mate:=str(contract.get("helper",""))
			if lead.is_empty() or mate.is_empty() or lead==mate: continue
			if used.has(lead) or used.has(mate) or live.has(lead) or live.has(mate) or not queued_owners.has(lead) or not queued_owners.has(mate): continue
			var a: Dictionary=Accounts.owner(career,lead)
			var h: Dictionary=Accounts.owner(career,mate)
			if a.is_empty() or h.is_empty() or not Activity.can_play(career,a,day,minute) or not Activity.can_play(career,h,day,minute): continue
			var loan:=Accounts.background_profile(career,a,day,aliases,minute)
			var helper:=Accounts.background_profile(career,h,day,aliases,minute)
			if loan.is_empty() or helper.is_empty() or not DarknetDuo.loan(loan) or str(loan.get("darknet_duo_partner",""))!=str(helper.get("id","")): continue
			if Moderation.banned(career,str(loan["id"]),day) or Moderation.banned(career,str(helper["id"]),day): continue
			loans.append(loan)
			helpers.append(helper)
		for group in ranked_paid_pairs(career,helpers,loans,search_now):
			for worker in group: paid_owners[Accounts.owner_id(str(worker["id"]))]=true
	var blocked := {}
	for blocked_id in Rules.social(career)["blocked"]:
		blocked[blocked_id] = true
	for p in table:
		if DarknetDuo.loan(p): continue
		var id := str(p["id"])
		var owner := Accounts.owner_id(id)
		if queued_only and (not queued_owners.has(owner) or paid_owners.has(owner)): continue
		# Exactly one autonomous account per physical NPC in both LIVE and
		# human searches. Explicit party invitations were handled above.
		if owner!="you" and (aliases.has(owner) or career.get("darknet_service",{}).get("npc_active",{}).has(owner) or career.get("darknet_service",{}).get("npc_helpers",{}).has(owner)):
			if not selected_accounts.has(owner):
				var person: Dictionary=Accounts.owner(career,owner)
				selected_accounts[owner]=Accounts.background_profile(career,person,day,aliases,minute) if not person.is_empty() else {}
			var selected: Dictionary=selected_accounts[owner]
			if selected.is_empty() or str(selected["id"])!=id or DarknetDuo.loan(selected): continue
			p=selected
		if not used.has(owner) and not live.has(owner) and not live.has(id) and not blocked.has(id) and not blocked.has(owner) and not Moderation.banned(career, id, day) and Activity.commitment(career,by_id.get(owner,{}),day,minute).is_empty() and (search_range < 0 or Activity.can_play(career,by_id.get(owner,{}),day,minute)):
			if queued_only and search_range>=0 and not Queue.compatible_candidate(queued_owners,p,center,search_range,search_now): continue
			if potential_account_buyer(p):
				var gap := absf(float(p["elo"]) - center)
				if gap <= ACCOUNT_BUYER_MAX_GAP and (search_range < 0 or gap <= float(search_range)):
					rare_candidates.append(p)
			else:
				candidates.append(p)
				if diagnostics is Dictionary and (search_range<0 or absf(float(p["elo"])-center)<=float(search_range)):
					compatible+=1
	if diagnostics is Dictionary:
		# Exactly the ordinary eligible pool used by this attempt. Special
		# account rolls cannot replace the required ordinary minimum.
		diagnostics["compatible"]=compatible
		diagnostics["queued"]=Queue.count(career)
	if candidates.size() < 10-fixed.size():
		return {}
	RankedPolicy.order_candidates(candidates,center)
	RankedPolicy.order_candidates(rare_candidates,center)
	# Normal searches sample nearby players; wide searches occasionally mix much larger rank ranges.
	var wide := rng.randf() < 0.22
	var pool_size := mini(candidates.size(), 260 if wide else 34)
	var pool: Array = candidates.slice(0, pool_size)
	# Unscheduled simulations use the same elite diversity, without changing
	# explicit search ranges or the ordinary beginner simulation.
	if search_range < 0 and center >= 2000.0:
		var preferred_radius := Rules.base_search_radius(center)
		var preferred: Array = candidates.filter(func(p: Dictionary) -> bool: return absf(float(p["elo"])-center) <= preferred_radius)
		if preferred.size() >= 10-fixed.size():
			pool = preferred
			wide = true
	if search_range >= 0:
		pool = RankedPolicy.within(candidates,center,search_range)
		if pool.size() < 10-fixed.size():
			return {}
		wide = search_range >= 400
		if search_range >= 999999:
			pool = candidates.duplicate()
	var picked: Array = []
	# Exactly one rare roll per successful ordinary lobby; never roll per slot.
	if allow_rare and not rare_candidates.is_empty():
		picked.append(rare_candidates[rng.randi_range(0, rare_candidates.size() - 1)])
	var assembled := assemble_ranked(career,fixed,pool,picked,pool.duplicate() if queued_only else candidates,day,minute,rng,wide,queued_only)
	if assembled.is_empty(): return {}
	var best_a: Array = assembled["ours"]
	var best_b: Array = assembled["theirs"]
	var party_groups: Array = assembled["party_groups"]
	var our_avg := average(best_a)
	var enemy_avg := average(best_b)
	var mixed := Rules.mixed_party(career,party)
	if search_range>=0 and not queued_only:
		for player in best_a+best_b:
			if str(player["id"])!="you":
				Activity.recover_break(Accounts.owner(career,str(player["id"])),day,minute)
	var lobby := {"ranked_grief_v1":true,"grief_day":int(career.get("day",1)),"ours": _snapshot(best_a, ranks, career), "theirs": _snapshot(best_b, ranks, career), "our_avg": our_avg, "enemy_avg": enemy_avg, "gain": reward(our_avg, enemy_avg, true,mixed), "loss": reward(our_avg, enemy_avg, false,mixed), "mixed_party": mixed, "map": map_name, "server": "EU CENTRAL", "wide": wide, "search_range": search_range, "search_center": center, "party_ids": party.duplicate(), "party_groups": party_groups}
	MatchIdentity.freeze(career,lobby,best_a,best_b)
	Accounts.freeze_alt_motives(career,lobby,day,[best_a,best_b])
	return lobby

static func open_npc_parties(career: Dictionary) -> Array:
	var day := int(career.get("day",1))
	var minute := int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))
	var live := {}
	for id in live_ids(career): live[id]=true
	var blocked := {}
	var lfg_locked := LFG.locked(career)
	for id in Queue.reserved(career): lfg_locked[Accounts.owner_id(str(id))]=true
	# Resolve social state once for this synchronous query, not for each NPC.
	for id in Rules.social(career)["blocked"]: blocked[id]=true
	var candidates: Array = []
	for p in career.get("faceit_players",[]):
		var member := str(p["id"])
		if not live.has(member) and not lfg_locked.has(Accounts.owner_id(member)) and not blocked.has(member) and not blocked.has(Accounts.owner_id(member)) and not Moderation.banned(career,member,day) and not potential_account_buyer(p) and Activity.can_play(career,p,day,minute):
			candidates.append(p)
	return NPCParties.form(candidates,day,minute,career).map(func(group: Array) -> Array: return NPCParties.ids(group))

# Controller admission: the same search becomes an ordinary group in the
# dispatcher. Only validation and eventual result delivery know its controller.
static func registered_ranked_group(career: Dictionary, day: int, minute: int, by_id: Dictionary, busy: Dictionary) -> Array:
	var human: Dictionary=Queue.state(career)["human"]
	var now := Queue.stamp(day,minute)
	var since := int(human.get("since",now))
	if human.get("phase","")!="SEARCHING" or now<since or now-since>=Queue.MAX_WAIT_MINUTES: return []
	if not Accounts.signed_in(career) or Moderation.banned(career,"you",day) or Injuries.blocked(career,day) or Queue.cooldown_remaining(career,"you",now)>0: return []
	var party: Array=human.get("party",[])
	if not Rules.queue_party_reason(career,party).is_empty(): return []
	var group: Array=[player_profile(career)]
	var owners := {"you":true}
	for raw in party:
		var id := str(raw)
		var owner := Accounts.owner_id(id)
		var person: Dictionary=by_id.get(owner,{})
		if owners.has(owner) or busy.has(owner) or person.is_empty() or Moderation.banned(career,owner,day) or Moderation.banned(career,id,day) or Queue.cooldown_remaining(career,id,now)>0 or not Activity.can_play(career,person,day,minute): return []
		if Activity.aim_busy(person,day,minute) or Generations.retired(career,owner): return []
		var selected := profile(career,id)
		if selected.is_empty() or DarknetDuo.loan(selected): return []
		owners[owner]=true
		group.append(selected)
	return group

# A single assembly attempt, used by all live controller types and the
# historical fallback. Selection never prioritizes the interactive account.
static func ranked_blocked(career: Dictionary, person: Dictionary) -> bool:
	var id := str(person["id"])
	return id!="you" and (Rules.is_blocked(career,id) or Rules.is_blocked(career,Accounts.owner_id(id)))

# A failed random party roll is not proof that a lobby is impossible.
# Pack complete registered groups into the two five-slot sides. At most 36
# capacity states are retained per group. No unqueued person is introduced.
static func ranked_pack_registered(career: Dictionary, fixed: Array, pool: Array, picked: Array, paid_groups: Array, explicit_groups: Array, entries: Dictionary, now: int, rng: RandomNumberGenerator, wide: bool) -> Dictionary:
	var locked := LFG.locked(career)
	var occupied := explicit_ranked_owners([fixed])
	var present: Dictionary={}
	for person in pool:
		present[str(person["id"])]=person
	for group in paid_groups:
		for person in group:
			present[str(person["id"])]=person
			locked[Accounts.owner_id(str(person["id"]))]=true
	for group in explicit_groups:
		if group.size()>1:
			for person in group: locked[Accounts.owner_id(str(person["id"]))]=true
	var explicit_owners := explicit_ranked_owners(explicit_groups)
	var lfg_groups := LFG.ready_groups(career,pool,now).filter(func(group):
		return not group.any(func(person): return explicit_owners.has(Accounts.owner_id(str(person["id"])))))
	var groups: Array=[]
	var assigned: Dictionary={}
	for group in explicit_groups+paid_groups+lfg_groups:
		if group.size()<2 or group.size()>5: continue
		var members: Array=[]
		var owners: Dictionary={}
		for person in group:
			var id := str(person["id"])
			var owner := Accounts.owner_id(id)
			if not present.has(id) or occupied.has(owner) or assigned.has(owner) or owners.has(owner): break
			members.append(present[id])
			owners[owner]=true
		if members.size()!=group.size(): continue
		groups.append(members)
		assigned.merge(owners)
	groups.sort_custom(func(a: Array,b: Array) -> bool:
		var sa := Queue.group_since(entries,a,now)
		var sb := Queue.group_since(entries,b,now)
		if sa!=sb: return sa<sb
		var ka := ",".join(PackedStringArray(NPCParties.ids(a)))
		var kb := ",".join(PackedStringArray(NPCParties.ids(b)))
		var pa := RankedPolicy.priority_key(ka,now)
		var pb := RankedPolicy.priority_key(kb,now)
		return ka<kb if pa==pb else pa<pb)
	var solos := pool.filter(func(person):
		var owner := Accounts.owner_id(str(person["id"]))
		return not occupied.has(owner) and not locked.has(owner) and not assigned.has(owner))
	var states: Dictionary={Vector2i(fixed.size(),0):{"a":[],"b":[]}}
	for group in groups:
		var next := states.duplicate()
		for raw_key in states:
			var key: Vector2i=raw_key
			var plan: Dictionary=states[key]
			for side in range(2):
				var target := key+Vector2i(group.size(),0) if side==0 else key+Vector2i(0,group.size())
				if target.x>5 or target.y>5 or next.has(target): continue
				var a: Array=plan["a"].duplicate()
				var b: Array=plan["b"].duplicate()
				if side==0: a.append(group)
				else: b.append(group)
				next[target]={"a":a,"b":b}
		states=next
	var viable: Array=[]
	var smallest := 11
	for raw_key in states:
		var key: Vector2i=raw_key
		var count := key.x+key.y
		var remaining := 10-count
		if remaining<picked.size() or remaining>solos.size()+picked.size(): continue
		if count<smallest:
			smallest=count
			viable.clear()
		if count==smallest: viable.append(key)
	if viable.is_empty(): return {}
	var best: Dictionary=states[viable[rng.randi_range(0,viable.size()-1)]]
	var a: Array=fixed.duplicate()
	var b: Array=[]
	var marks: Array=[]
	if fixed.size()>1: marks.append(NPCParties.ids(fixed))
	for group in best["a"]:
		a.append_array(group)
		marks.append(NPCParties.ids(group))
	for group in best["b"]:
		b.append_array(group)
		marks.append(NPCParties.ids(group))
	var selected := picked.duplicate()
	var waiting := func(id: String) -> int: return Queue.waiting_in(entries,id,now)
	var chosen: Array=a+b+selected
	var no_rivals:=chosen.size()<9 and RankedPolicy.has_no_rival_inputs(solos,chosen)
	while a.size()+b.size()+selected.size()<10:
		if solos.is_empty(): return {}
		var choice:=RankedPolicy.pick_index(solos,rng,waiting,chosen,no_rivals)
		selected.append(solos.pop_at(choice))
		chosen.append(selected.back())
	var teams := RankedPolicy.partition(a,b,selected,rng,wide)
	if teams.is_empty(): return {}
	return {"ours":teams[0],"theirs":teams[1],"party_groups":marks}

static func ranked_assemble_viable(career: Dictionary, fixed: Array, pool: Array, picked: Array, paid_groups: Array, explicit_groups: Array, entries: Dictionary, day: int, minute: int, rng: RandomNumberGenerator, wide: bool) -> Dictionary:
	if fixed.is_empty() or fixed.size()>5 or pool.size()+paid_groups.size()*2+picked.size()<10-fixed.size(): return {}
	# Only the working pool and picked rows are consumed. assemble_ranked
	# reads its candidate source through filter() before the first take().
	var assembled := assemble_ranked(career,fixed,pool.duplicate(),picked.duplicate(),pool,day,minute,rng,wide,true,paid_groups,explicit_groups,entries)
	if not assembled.is_empty(): return assembled
	var now := Queue.stamp(day,minute)
	assembled=ranked_pack_registered(career,fixed,pool,picked,paid_groups,explicit_groups,entries,now,rng,wide)
	# Optional rare accounts cannot make an otherwise valid room impossible.
	if assembled.is_empty() and not picked.is_empty():
		assembled=ranked_pack_registered(career,fixed,pool,[],paid_groups,explicit_groups,entries,now,rng,wide)
	return assembled

static func ranked_attempt(career: Dictionary, search: Dictionary, candidates: Array, duo_loans: Array, rare: Array, day: int, minute: int, rng: RandomNumberGenerator, explicit_groups: Array = [], entry_view: Variant = null, allow_rare: bool = true, diagnostics: Dictionary = {}, live_band: LiveBand.AnchorIndex = null) -> Dictionary:
	var now := Queue.stamp(day,minute)
	var fixed: Array=search["fixed"]
	var center := average(fixed)
	var radius := RankedPolicy.radius_at(center,int(search["since"]),now)
	if radius<0: return {}
	var paid_groups: Array=[]
	var blocked_by_anchor := fixed.any(func(person): return str(person["id"])=="you")
	var minimum_slots := 0 if blocked_by_anchor else 10-fixed.size()
	var pool: Array
	if live_band!=null and fixed.size()==1 and not blocked_by_anchor and explicit_groups.is_empty() and duo_loans.is_empty() and entry_view is Dictionary and live_band.covers(candidates,entry_view,now,fixed[0]):
		pool=live_band.pool(fixed[0],radius,minimum_slots)
	else:
		pool=ranked_candidate_pool(career,candidates,duo_loans,fixed,center,radius,now,paid_groups,explicit_groups,entry_view,minimum_slots)
	# A block is a pre-existing incompatibility between two accounts, not a
	# priority. Filter it before assembly whenever the anchor makes it known.
	if blocked_by_anchor:
		pool=pool.filter(func(person): return not ranked_blocked(career,person))
		paid_groups=paid_groups.filter(func(group): return not group.any(func(person): return ranked_blocked(career,person)))
		if allow_rare: rare=rare.filter(func(person): return not ranked_blocked(career,person))
	if pool.size()+paid_groups.size()*2<10-fixed.size(): return {}
	var entries: Dictionary=entry_view if entry_view is Dictionary else Queue.entries_of(career)
	var picked: Array=[]
	if allow_rare:
		var eligible := Queue.compatible_pool(entries,rare,center,mini(radius,ACCOUNT_BUYER_MAX_GAP),now)
		if rare_account_buyer_roll(rng) and not eligible.is_empty():
			picked.append(eligible[rng.randi_range(0,eligible.size()-1)])
	if not diagnostics.is_empty(): diagnostics["viable_count"]=true
	var assembled := ranked_assemble_viable(career,fixed,pool,picked,paid_groups,explicit_groups,entries,day,minute,rng,radius>=400)
	if assembled.is_empty(): return {}
	# A blocked candidate must not prevent a valid unrelated NPC room.
	# Retry only without the incompatible controller group, never to give
	# that controller a better composition or a second invitation roll.
	var selected: Array=assembled["ours"]+assembled["theirs"]
	if selected.any(func(person): return str(person["id"])=="you") and selected.any(func(person): return ranked_blocked(career,person)):
		if blocked_by_anchor: return {}
		var controller_groups := explicit_groups.filter(func(group): return group.any(func(person): return str(person["id"])=="you"))
		var omitted := explicit_ranked_owners(controller_groups)
		omitted["you"]=true
		var retry_pool := pool.filter(func(person): return not omitted.has(Accounts.owner_id(str(person["id"]))))
		assembled=ranked_assemble_viable(career,fixed,retry_pool,picked,paid_groups,explicit_groups,entries,day,minute,rng,radius>=400)
		if assembled.is_empty(): return {}
	assembled["radius"]=radius
	assembled["center"]=center
	return assembled

# Rotate the already selected teams for the interactive UI. No selection,
# reroll, extra player or Elo exception is performed at this boundary.
static func dispatched_player_lobby(career: Dictionary, assembled: Dictionary, day: int, now: int) -> Dictionary:
	var ours: Array=assembled["ours"]
	var theirs: Array=assembled["theirs"]
	if not ours.any(func(person): return str(person["id"])=="you"):
		var swap := ours
		ours=theirs
		theirs=swap
	# All interactive result consumers use scoreboard[0] for the human.
	# Preserve the chosen teams/party groups; only normalize presentation order.
	ours=ours.duplicate()
	var human_index := ours.find_custom(func(person): return str(person["id"])=="you")
	if human_index<0: return {}
	if human_index>0:
		ours.push_front(ours.pop_at(human_index))
	var human: Dictionary=Queue.state(career)["human"]
	var party: Array=human.get("party",[])
	var ranks := {}
	var table := account_ladder(career)
	for i in range(table.size()): ranks[table[i]["id"]]=i+1
	for person in ours+theirs:
		if not ranks.has(person["id"]): return {}
	var a := average(ours)
	var b := average(theirs)
	var mixed := Rules.mixed_party(career,party)
	var lobby := {"ranked_grief_v1":true,"grief_day":day,"ours":_snapshot(ours,ranks,career),"theirs":_snapshot(theirs,ranks,career),"our_avg":a,"enemy_avg":b,"gain":reward(a,b,true,mixed),"loss":reward(a,b,false,mixed),"mixed_party":mixed,"map":"MIRAGE","server":"EU CENTRAL","wide":int(assembled["radius"])>=400,"search_range":assembled["radius"],"search_center":assembled["center"],"search_wait_minutes":now-int(human.get("since",now)),"party_ids":party.duplicate(),"party_groups":assembled["party_groups"],"queue_accepted":9}
	MatchIdentity.freeze(career,lobby,ours,theirs)
	if not Accounts.matches_session(career,lobby) or not matches_npc_sessions(career,lobby): return {}
	Accounts.freeze_alt_motives(career,lobby,day,[ours,theirs])
	return lobby

# UI and planner consume only the offer already selected by the dispatcher.
# No second pass, private pool, random roll or reservation for a preferred user.
static func search_shared(career: Dictionary, _party: Array, map_name: String, _seed_value: int, _radius: int, _extra_excluded: Array = [], diagnostics: Variant = null) -> Dictionary:
	if diagnostics is Dictionary:
		diagnostics["queued"]=Queue.count(career)
		var human: Dictionary=Queue.state(career)["human"]
		var measured: Dictionary=human.get("diagnostics",{})
		if int(measured.get("stamp",-1))==int(diagnostics.get("stamp",-2)) and int(measured.get("radius",-1))==int(diagnostics.get("radius",-2)) and int(measured.get("queued",-1))==Queue.count(career):
			diagnostics["compatible"]=int(measured.get("compatible",-1))
	var lobby := Queue.take_offer(career)
	if not lobby.is_empty(): lobby["map"]=map_name
	return lobby

static func claim_shared(career: Dictionary, lobby: Dictionary) -> void:
	Queue.consume(career,lobby)
	var day := int(career.get("day",1))
	var minute := int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))
	for player in lobby.get("ours",[])+lobby.get("theirs",[]):
		if str(player["id"])!="you":
			Activity.recover_break(Accounts.owner(career,str(player["id"])),day,minute)

static func npc_party(career: Dictionary, id: String) -> Array:
	if not Rules.available(career,id,int(career.get("day",1)),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))):
		return []
	for members in open_npc_parties(career):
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

static func recent_loss_streak(p: Dictionary) -> int:
	var history: Variant=p.get("history",[])
	if not history is Array: return 0
	var losses:=0
	for index in range(history.size()-1,-1,-1):
		var row: Variant=history[index]
		if not row is Dictionary or not row.get("won") is bool or row["won"]: break
		losses+=1
		if losses>=3: break
	return losses

static func _snapshot(team: Array, ranks: Dictionary, career: Dictionary = {}) -> Array:
	var out: Array = []
	for p in team:
		Roles.init_profile(p)
		# Stats reads history without mutating it; reuse the same result for the badge.
		var recent := stats(p)
		out.append({"dynamic_career":{"motivation":p.get("dynamic_career",{}).get("motivation",70.0)},"ranked_psychology":p.get("ranked_psychology",{}).duplicate(true),"_ac_mode":AntiCheat.mode(p),"_ac_model":AntiCheat.EFFECTS_VERSION,"condition": CombatInputSnapshot.field("condition",Form.ensure(p)), "development": CombatInputSnapshot.field("development",Attributes.ensure(p)), "preferred_role": p["preferred_role"], "role_skills": p["role_skills"].duplicate(true), "role_matches": p["role_matches"].duplicate(true), "id": p["id"], "name": p["name"], "elo": p["elo"], "country": p["country"], "skill": p["skill"], "matches": p["matches"], "rank": ranks[p["id"]], "respect": Respect.score(career,p,int(ranks[p["id"]]),true), "stats": recent, "account_id": str(p.get("account_id", "")), "potential_smurf": Accounts.suspected(p, recent), "account_buyer": bool(p.get("account_buyer", false)), "potential_account_buyer": potential_account_buyer(p), "form": float(p.get("career_life", {}).get("form", 0.0)), "club": "" if bool(p.get("is_alias", false)) else str(p.get("career_life", {}).get("club", ""))})
		out.back()["grief_protected"]=RankedGrief.protected_player(p)
		out.back()["recent_loss_streak"]=recent_loss_streak(p)
	return out

static func _allocate(team: Array, total: int, cap: int, rng: RandomNumberGenerator, weighted: bool) -> Array:
	var amounts: Array = [0, 0, 0, 0, 0]
	var weights: Array[int] = []
	var sum := 0
	for p in team:
		var weight := maxi(1, roundi(Form.effective_ovr(float(p["skill"]),Form.ensure(p)) / 12.0)) if weighted else 1
		weights.append(weight)
		sum += weight
	for k in range(mini(total, cap * 5)):
		if sum <= 0:
			break
		var pick := rng.randi_range(1, sum)
		for n in range(5):
			pick -= weights[n]
			if pick <= 0:
				amounts[n] += 1
				if int(amounts[n]) >= cap:
					sum -= weights[n]
					weights[n] = 0
				break
	return amounts

static func match_stats(lobby: Dictionary, result: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var rounds: int = result["rounds"].size()
	for is_ours in [true, false]:
		var team: Array = lobby["ours"] if is_ours else lobby["theirs"]
		var kills: int = int(result["our_kills"] if is_ours else result["enemy_kills"])
		var deaths: int = int(result["enemy_kills"] if is_ours else result["our_kills"])
		var individual_kills := _allocate(team, kills, rounds * 5, rng, true)
		var individual_deaths := _allocate(team, deaths, rounds, rng, false)
		for i in range(5):
			out[team[i]["id"]] = {"won": bool(result["won"]) == is_ours, "kills": individual_kills[i], "deaths": individual_deaths[i], "headshots": Headshots.aggregate_headshots(team[i],int(individual_kills[i]),rng)}
	return out

# Legacy aggregate helper; current background matches use the full round engine.
static func _background_entry(rng: RandomNumberGenerator, won: bool, kills: int, deaths: int, rounds: int, profile: Dictionary = {}) -> Dictionary:
	var assists := roundi(float(rounds) * rng.randf_range(0.12, 0.35))
	var damage := roundi(float(kills) * rng.randf_range(75.0, 100.0) + float(assists) * rng.randf_range(12.0, 30.0) + float(rounds) * rng.randf_range(2.0, 10.0))
	var survival := clampf(1.0 - float(deaths) / maxf(1.0, rounds), 0.0, 1.0)
	var impact := 1.0 - exp(-float(kills + assists) / maxf(1.0, rounds))
	var kas := survival + (1.0 - survival) * impact
	var rating := RatingModel.calculate(kills,deaths,assists,kas,rounds)
	return {"won": won, "kills": kills, "deaths": deaths, "headshots": Headshots.aggregate_headshots(profile,kills,rng), "rounds": rounds, "damage": damage, "rating": rating}

static func _append(profile: Dictionary, entry: Dictionary, delta: int, totals: Accounts.DetailStats.LiveTotals=null,prepared_elo: int=-1) -> void:
	var old_elo := int(profile["elo"])
	profile["elo"] = prepared_elo if prepared_elo>=FLOOR else maxi(FLOOR, old_elo + delta)
	if not entry.has("elo_before"): entry["elo_before"]=old_elo
	entry["elo_after"]=int(profile["elo"])
	entry["elo_delta_actual"]=int(profile["elo"])-old_elo
	var match_day := int(entry.get("day",0))
	if match_day>0:
		var period := Rules.season_period(match_day)
		RecentStats.record_season_peak(profile,entry,period,(period-1)*Rules.SEASON_DAYS+1)
	if profile.has("career_life"):
		profile["career_life"]["peak_elo"] = maxi(int(profile["career_life"]["peak_elo"]), int(profile["elo"]))
	if profile.has("peak_elo"):
		profile["peak_elo"] = maxi(int(profile["peak_elo"]), int(profile["elo"]))
	Accounts.record_result(profile,bool(entry.get("won",false)))
	profile["matches"] = int(profile["matches"]) + 1
	Accounts.DetailStats.record_match(profile,entry,delta,totals)
	if profile.has("faceit_account_payload"):
		var payload: Dictionary=profile["faceit_account_payload"]
		var archive: Array=payload.get("history",[])
		archive.append(entry.duplicate(true))
		payload["history"]=archive.slice(maxi(0,archive.size()-20))
	var history: Array = profile["history"]
	history.append(entry)
	if not bool(profile.get("is_alias",false)) and profile.has("career_life"):
		Chronicle.match_result(profile,entry,int(entry.get("day",1)),"FACEIT")
	while history.size() > 20:
		history.pop_front()

const NewsSnapshot = preload("res://scripts/news_event_snapshot.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
const MonthlyLadder = preload("res://scripts/faceit_monthly_ladder.gd")
const MatchArchive = preload("res://scripts/profile_match_archive.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const LinkChannels = preload("res://scripts/link_channel_store.gd")
const TrainingPlan = preload("res://scripts/npc_training_plan.gd")
const DarknetDuo = preload("res://scripts/darknet_duo.gd")

# Validate all stamped NPC slots before any player or world counters change.
static func matches_npc_sessions(career: Dictionary, lobby: Dictionary) -> bool:
	return npc_session_mismatch(career,lobby).is_empty()

static func npc_session_mismatch(career: Dictionary, lobby: Dictionary) -> String:
	if not lobby.has(MatchIdentity.KEY): return ""
	for side in ["ours","theirs"]:
		for member in lobby.get(side,[]):
			if not member is Dictionary: return "INVALID_ROSTER"
			var id := str(member.get("id",""))
			if id=="you": continue
			var person := RosterLookup.active(career.get("faceit_players",[]),Accounts.owner_id(id))
			if not MatchIdentity.matches_npc(career,lobby,id,person): return id if not id.is_empty() else "EMPTY_SLOT"
	return ""

# One preflight for interactive, scheduled and direct ranked settlement.
# Reject malformed/foreign scoreboards before any counters or archive mutate.
static func ranked_result_matches_lobby(lobby: Dictionary,result: Dictionary) -> bool:
	if not Batch._valid_result(result): return false
	var expected := {}
	var owners := {}
	var human_count := 0
	for side in range(2):
		var team: Variant = lobby.get("ours" if side==0 else "theirs")
		if not team is Array or team.size()!=5: return false
		for member in team:
			if not member is Dictionary: return false
			var id := str(member.get("id",""))
			var owner := Accounts.owner_id(id)
			if id.is_empty() or owner.is_empty() or expected.has(id) or owners.has(owner): return false
			expected[id]=side
			owners[owner]=true
			if id=="you":
				if side!=0: return false
				human_count+=1
	if human_count!=1 or result["scoreboard"][0].get("id")!="you": return false
	if str(result.get("map",""))!=str(lobby.get("map","")): return false
	var played_lobby: Variant = result.get("lobby",{})
	if not played_lobby is Dictionary: return false
	if lobby.has(MatchIdentity.KEY) and played_lobby.get(MatchIdentity.KEY)!=lobby[MatchIdentity.KEY]: return false
	if lobby.has("match_start") and played_lobby.get("match_start")!=lobby["match_start"]: return false
	for row in result["scoreboard"]:
		var id: String = row["id"]
		if not expected.has(id) or int(row["team"])!=int(expected[id]): return false
		expected.erase(id)
	return expected.is_empty() and not NewsSnapshot.match_card(result).is_empty()

static func apply_match(career: Dictionary, lobby: Dictionary, result: Dictionary, simulate_background: bool = true) -> bool:
	if not str(result.get("profile_match_id","")).is_empty() or not ranked_result_matches_lobby(lobby,result): return false
	if not Accounts.matches_session(career,lobby) or not matches_npc_sessions(career,lobby): return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var details := {}
	var board: Array = result.get("scoreboard", [])
	if lobby.has("match_start") and result.get("lobby") is Dictionary and not result["lobby"].has("match_start"): result["lobby"]["match_start"]=lobby["match_start"]
	var result_lobby: Variant=result.get("lobby",{})
	var started_at: Variant=lobby.get("match_start",result_lobby.get("match_start",-1) if result_lobby is Dictionary else -1)
	var party_evidence:=MatchParties.capture(lobby,board)
	if not party_evidence.is_empty(): result.merge(party_evidence,true)
	var match_id := MatchArchive.record(career,result,int(career.get("day",1)),int(career.get("calendar",{}).get("minute",-1)))
	if match_id.is_empty(): return false
	result["profile_match_id"] = match_id
	var news_card := NewsSnapshot.match_card(result) if board.any(func(p): return int(p.get("kills",0))>=35) else {}
	var recorded_times:=MatchDate.stamps(career.get("profile_match_archive",{}).get("maps",{}).get(match_id,{}))
	if not news_card.is_empty(): news_card.merge(recorded_times,true)
	if board.size() == 10:
		for p in board:
			var entry: Dictionary = p.duplicate(true)
			entry["won"] = bool(result["won"]) == (int(p["team"]) == 0)
			entry["rounds"] = result["rounds"].size()
			entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
			entry["day"] = int(career.get("day",1))
			if MatchDate.valid_stamp(started_at): entry["started_at"]=int(started_at)
			entry.merge(recorded_times,true)
			entry["map"] = str(result.get("map",""))
			entry["profile_match_id"] = match_id
			entry["score"] = "%d:%d" % [result["our_score"],result["enemy_score"]] if int(p["team"])==0 else "%d:%d" % [result["enemy_score"],result["our_score"]]
			if int(entry.get("kills",0))>=35 and not news_card.is_empty(): entry["news_match"]=news_card
			details[p["id"]] = entry
	else:
		details = match_stats(lobby, result, rng)
	result["player_stats"] = details
	var history: Array = career.get("faceit_history", [])
	history.append(details["you"])
	while history.size() > 20:
		history.pop_front()
	career["faceit_history"] = history
	var by_id := {}
	for p in career["faceit_players"]:
		by_id[p["id"]] = p
	var delta := int(result["elo_delta"])
	var teams := [[], []]
	for side in range(2):
		for p in lobby["ours" if side == 0 else "theirs"]:
			var id := str(p["id"])
			if id == "you":
				teams[side].append({"id": "you", "elo": int(career["elo"])})
			else:
				var owner := Accounts.owner_id(id)
				if by_id.has(owner):
					var record: Dictionary = Accounts.alias_record(career, id) if id != owner else by_id[owner]
					if not record.is_empty():
						teams[side].append(record)
	var deltas := {}
	if teams[0].size() == 5 and teams[1].size() == 5:
		deltas = Balance.npc_deltas(teams[0], teams[1], delta)
		result["elo_delta"] = int(deltas.get("you", delta))
	for is_ours in [true, false]:
		for p in (lobby["ours"] if is_ours else lobby["theirs"]):
			var id: String = p["id"]
			var owner := Accounts.owner_id(id)
			if id != "you" and by_id.has(owner):
				var person: Dictionary = by_id[owner]
				var record: Dictionary = Accounts.alias_record(career, id) if id != owner else person
				if record.is_empty():
					continue
				var before_elo:=int(record["elo"])
				_append(record, details[id], int(deltas.get(id, delta if is_ours else -delta)))
				Accounts.record_alt_usage(person,record,details[id],lobby,false,career)
				MatchArchive.record_elo(career,match_id,details[id])
				Moderation.record_npc_loss(career,record,details[id],result,int(career["day"]))
				if bool(record.get("darknet_contract",false)):
					var services = load("res://scripts/darknet_service.gd")
					details[id]["elo_delta"]=int(record["elo"])-before_elo
					services.record_npc_match(career,record,str(match_id),int(record["elo"])-before_elo,int(career["day"]),result)
				TrainingPlan.observe(person,details[id],int(career["day"]))
				if not bool(record.get("darknet_contract",false)):
					MonthlyLadder.record(career,person,id,bool(details[id]["won"]),int(career["day"]),match_id)
				var end_at:=Activity.LifeTime.stamp(int(career["day"]),int(career.get("calendar",{}).get("minute",0)))
				Activity.LifeTime.record_elapsed(person,int(lobby.get("match_start",Activity.LifeTime.NONE)),end_at,"IN MATCH")
				Activity.record(person,int(career["day"]),int(career.get("calendar",{}).get("minute",0)))
				Roles.experience(person, str(details[id].get("role", person["preferred_role"])), 0.45 if bool(details[id]["won"]) else 0.30)
				Attributes.practice(person, str(result["map"]), str(details[id].get("role", "RIFLER")), float(details[id].get("rating", 1.0)), true,"FACEIT",result["rounds"].size(),int(career["day"]))
				Form.update(person,"MATCH",int(career["day"]),float(details[id].get("rating",1.0)),bool(details[id]["won"]),result["rounds"].size(),true)
				NPCParties.record_ranked(person,1 if bool(details[id]["won"]) else -1,int(career["day"]))
	Chemistry.record(career,result)
	RankedContacts.record(career,result,int(career.get("day",1)))
	_record_party_social(career,lobby,bool(result["won"]),rng,by_id,result.get("scoreboard",[]))
	LinkChannels.observe(career,str(match_id),result,by_id,int(career["day"]),int(career.get("calendar",{}).get("minute",0)))
	if simulate_background:
		advance_world(career, details.keys(), int(career.get("day", 1)) + 1)
	return true

static func advance_world(career: Dictionary, excluded: Array = [], target_day: int = -1, tree: SceneTree = null, clock_driven: bool = false, profile: Dictionary = {}) -> void:
	# Daily life, transfers, ranked settlement and chronicle all belong to
	# one world-advance checkpoint. A nested pass cannot publish half a day.
	if not IdentityCheckpoint.begin(career): return
	ensure_world(career)
	var s := Life.ensure(career)
	var today := int(career.get("day", 1)) if target_day < 0 else target_day
	for day in range(int(s["last_day"]) + 1, today + 1):
		var reserved := live_ids(career)
		# The human room is also an active ranked reservation. Include both
		# account slots and owners, even in a midnight/long overtime transition.
		if day==today:
			reserved.append_array(excluded)
			reserved.append_array(Queue.reserved(career))
			for id in reserved.duplicate():
				var owner := Accounts.owner_id(str(id))
				if not reserved.has(owner): reserved.append(owner)
		if tree!=null:
			await Life.daily(career,day,reserved,tree,clock_driven and day==today,profile)
		else:
			Life.daily(career,day,reserved,null,clock_driven and day==today,profile)
		if tree!=null: await tree.process_frame
		Accounts.daily(career, day)
		if tree!=null: await tree.process_frame
		var trading = load("res://scripts/darknet_trade.gd")
		trading.daily(career,day,reserved)
		if tree!=null: await tree.process_frame
		Moderation.review(career, day)
		if tree!=null: await tree.process_frame
		# Reserve the actual team calendar before forecasting or assigning
		# paid shifts. Otherwise a morning plan could overlap an appointment
		# created later in the same day. Existing live gates still apply.
		if day==int(career["day"]) and not bool(career.get("_world_generation_active",false)):
			var team_life=load("res://scripts/team_life.gd")
			if tree!=null: await team_life.plan(career,day,clock_driven,tree)
			else: team_life.plan(career,day,clock_driven)
		var services = load("res://scripts/darknet_service.gd")
		if tree!=null: await services.daily(career,day,reserved,tree)
		else: services.daily(career,day,reserved)
		if tree!=null: await tree.process_frame
		AntiCheat.daily(career,day)
		if tree!=null: await tree.process_frame
		if not clock_driven:
			if tree!=null:
				await _background_day_impl(career,excluded if day==today else [],day,tree)
			else:
				_background_day_impl(career,excluded if day==today else [],day)
		else:
			var totals: Dictionary = career.get("background_simulation",{})
			totals["last_day"] = day
			totals["last_maps"] = 0
			totals["last_rounds"] = 0
			career["background_simulation"] = totals
		var status_snapshot := LinkProfileStatus.faceit_snapshot(career,true) if not bool(career.get("_world_generation_active",false)) else {}
		var chronicle_budget: int=Time.get_ticks_usec()
		for p in career["faceit_players"]:
			Chronicle.observe(p,day)
			if not bool(career.get("_world_generation_active",false)):
				LinkIdentity.review_appearance(p,career.get("annual_awards",{}).get("honors",{}).get(str(p["id"]),{}),day)
				LinkProfileStatus.weekly(career,p,day,status_snapshot)
			if tree!=null and Time.get_ticks_usec()-chronicle_budget>=8000:
				await tree.process_frame
				chronicle_budget=Time.get_ticks_usec()
		Respect.refresh_ladder(career)
	IdentityCheckpoint.finish(career)

static func _background_day(career: Dictionary, excluded: Array, day: int, tree: SceneTree = null) -> void:
	if not IdentityCheckpoint.begin(career): return
	if tree!=null:
		await _background_day_impl(career,excluded,day,tree)
	else:
		_background_day_impl(career,excluded,day)
	IdentityCheckpoint.finish(career)

static func _background_day_impl(career: Dictionary, excluded: Array, day: int, tree: SceneTree = null) -> void:
	if BackgroundIdentity.completed(career,day): return
	var meta_snapshot := CSMeta.snapshot(day)
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 739391 + 593
	var busy := live_ids(career)
	# The offline daily resolver joins the same persisted owner-level queue used
	# by player search and LIVE. It does not create a parallel NPC-only pool.
	if tree!=null:
		await Queue.refresh(career,day,1080,busy,excluded,tree)
	else:
		Queue.refresh(career,day,1080,busy,excluded)
	# The daily fallback observes one real search poll three game minutes
	# after the evening arrivals, rather than granting an instant lobby.
	var search_minute := 1080+RankedPolicy.POLL_MINUTES
	Queue.refresh(career,day,search_minute,busy,excluded)
	var excluded_owners := {}
	for id in excluded + busy + Queue.reserved(career):
		excluded_owners[Accounts.owner_id(str(id))] = true
	var queued_entries := Queue.entries_of(career)
	var players: Array = []
	var persons := {}
	var aliases := Accounts.aliases_by_owner(career)
	for p in career["faceit_players"]:
		persons[p["id"]] = p
		if bool(p.get("faceit_no_account",false)) or excluded_owners.has(p["id"]) or not queued_entries.has(Accounts.owner_id(str(p["id"]))) or Moderation.banned(career, str(p["id"]), day):
			continue
		if not Activity.commitment(career,p,day,search_minute,true).is_empty():
			continue
		if Activity.day_type(p,day) in ["LATE NIGHT","DAY LEAVE","MARATHON"]:
			continue
		# Offline day simulation respects the same autonomous ranked intent as
		# the shared live queue. Availability alone is not consent to play FACEIT.
		if not Activity.can_play(career,p,day,search_minute,true) or Form.background_rest(p,day):
			Form.update(p,"REST",day,1.0,false,0,true,480,240)
			continue
		# Queue membership is the authoritative intent decision here; it
		# also includes NPCs entering through an active ranked-work contract.
		var profile:=Accounts.background_profile(career,p,day,aliases,search_minute)
		if not profile.is_empty(): players.append(profile)
	# Keep duo loans out of ordinary draws. A pair is admitted only together.
	var duo_loans:=players.filter(func(p):return DarknetDuo.loan(p))
	players=players.filter(func(p):return not DarknetDuo.loan(p))
	# Resolve only searches that are viable at the actual daily snapshot;
	# unlike the old resolver, never skip ahead through Elo stages.
	var jobs: Array = []
	var contract_snapshots: Array = []
	var groups: Array = []
	var group_parties: Array = []
	var now := Queue.stamp(day,search_minute)
	var attempted: Dictionary = {}
	var anchors := ranked_anchors(career,players,duo_loans,now)
	var cursor := 0
	while (players.size()>=9 or players.size()+duo_loans.size()>=10) and cursor<anchors.size():
		var search: Dictionary = anchors[cursor]
		cursor+=1
		if attempted.has(search["key"]): continue
		attempted[search["key"]]=true
		var assembled := ranked_attempt(career,search,players,duo_loans,[],day,search_minute,rng,[],null,false)
		if assembled.is_empty(): continue
		var center := float(assembled["center"])
		var radius := int(assembled["radius"])
		var group: Array = assembled["ours"]+assembled["theirs"]
		var queue_lobby := {"ours":assembled["ours"],"theirs":assembled["theirs"],"party_groups":assembled["party_groups"]}
		var rejected := Queue.invite(career,queue_lobby,day,search_minute)
		if not rejected.is_empty():
			players=players.filter(func(p): return Queue.queued(career,str(p["id"])))
			duo_loans=duo_loans.filter(func(p): return Queue.queued(career,str(p["id"])))
			anchors=ranked_anchors(career,players,duo_loans,now)
			cursor=0
			continue
		Queue.consume(career,queue_lobby,now)
		var selected: Dictionary = {}
		for p in group: selected[Accounts.owner_id(str(p["id"]))]=true
		players=players.filter(func(p): return not selected.has(Accounts.owner_id(str(p["id"]))))
		duo_loans=duo_loans.filter(func(p): return not selected.has(Accounts.owner_id(str(p["id"]))))
		anchors=ranked_anchors(career,players,duo_loans,now)
		cursor=0
		group_parties.append(assembled["party_groups"])
		var map_name: String = Attributes.MAPS[rng.randi_range(0, Attributes.MAPS.size() - 1)]
		groups.append(group)
		var job := Batch.job(group.slice(0, 5), group.slice(5, 10), map_name, int(rng.randi()),career)
		job["lobby"]["party_groups"]=group_parties[-1]
		job["lobby"]["search_center"]=center
		job["lobby"]["search_range"]=radius
		job["lobby"]["search_wait_minutes"]=now-int(search["since"])
		job["lobby"]["search_hour"]=18
		job["lobby"]["autonomous_search"]=true
		job["lobby"]["simulation_day"]=day
		job["lobby"]["ranked_grief_v1"]=day>0
		job["lobby"]["grief_day"]=day
		job["lobby"]["cs_meta"]=meta_snapshot
		Chemistry.freeze(career,job["lobby"],day)
		contract_snapshots.append(BackgroundContract.freeze(career,job))
		jobs.append(job)
	var batch := Batch.new()
	var results: Array = []
	if tree!=null:
		results = await batch.run_cooperative(jobs,tree)
	else:
		results = batch.run(jobs)
	var budget_start := Time.get_ticks_usec()
	var claimed := {}
	var follower_ranks := Followers.ranks(career)
	for n in range(mini(results.size(),jobs.size())):
		var result: Dictionary = results[n]
		var group: Array = groups[n]
		# Validate frozen identity before any per-match mutation. Preserve the
		# rejected compact result and its original inputs for reconciliation.
		var receipt := BackgroundReceipt.prepare(jobs[n],result,day)
		var proof_conflict := "INVALID_RECEIPT_INPUT" if day>0 and receipt.is_empty() else BackgroundReceipt.conflict(career,receipt)
		if proof_conflict=="ALREADY_SETTLED":
			BackgroundIdentity.mark_settled(jobs[n],claimed)
			continue
		if not proof_conflict.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,proof_conflict)
			continue
		var contract_conflict := BackgroundContract.verify(career,jobs[n],contract_snapshots[n])
		if not contract_conflict.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,contract_conflict)
			continue
		var conflict := BackgroundIdentity.prepare(career,jobs[n],result,group,persons,claimed)
		if not conflict.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,conflict)
			continue
		var job_lobby: Dictionary=jobs[n].get("lobby",{})
		if job_lobby.has("match_start") and result.get("lobby") is Dictionary and not result["lobby"].has("match_start"): result["lobby"]["match_start"]=job_lobby["match_start"]
		var started_at: Variant=job_lobby.get("match_start",result.get("lobby",{}).get("match_start",-1))
		var match_id := MatchArchive.record(career,result,day)
		if match_id.is_empty():
			BackgroundIdentity.preserve(career,jobs[n],result,day,"ARCHIVE_RECORD_REJECTED")
			continue
		var a: Array = group.slice(0, 5)
		var b: Array = group.slice(5, 10)
		var won := bool(result["won"])
		var deltas := Balance.npc_deltas(a, b, int(result["elo_delta"]))
		Generations.recycle_win(career,deltas,a if int(result["elo_delta"])>0 else b)
		var aa: Array = a.map(func(p: Dictionary) -> Dictionary: return persons[Accounts.owner_id(str(p["id"]))])
		var bb: Array = b.map(func(p: Dictionary) -> Dictionary: return persons[Accounts.owner_id(str(p["id"]))])
		Chemistry.record(career,result,day)
		RankedContacts.record(career,result,day)
		Life.social_match(aa, bb, won, rng,career,day)
		if not group_parties[n].is_empty():
			Life.party_match(career,{"ours":a,"theirs":b,"party_groups":group_parties[n]},won,rng,persons,day)
		var report_rows := {}
		var rounds := int(result["round_count"])
		var news_card := NewsSnapshot.match_card(result) if day>0 and result["scoreboard"].any(func(p): return int(p.get("kills",0))>=35) else {}
		for row in result["scoreboard"]:
			var entry: Dictionary = row.duplicate()
			var id := str(entry["id"])
			var side := int(entry["team"])
			entry["won"] = won == (side == 0)
			entry["rounds"] = rounds
			entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
			entry["map"] = result["map"]
			entry["score"] = "%d:%d" % [int(result["our_score"]), int(result["enemy_score"])] if side == 0 else "%d:%d" % [int(result["enemy_score"]), int(result["our_score"])]
			entry["profile_match_id"] = match_id
			entry["engine_version"] = result["engine_version"]
			entry["cs_meta_version"] = int(result.get("cs_meta_version",0))
			entry["day"] = day
			if MatchDate.valid_stamp(started_at): entry["started_at"]=int(started_at)
			entry["seed"] = result["seed"]
			entry["elo_delta"] = int(deltas[id])
			if int(entry.get("kills",0))>=35 and not news_card.is_empty(): entry["news_match"]=news_card
			report_rows[id] = entry
			var person: Dictionary = persons[Accounts.owner_id(id)]
			var record: Dictionary = Accounts.alias_record(career, id) if id != person["id"] else person
			var before_elo:=int(record["elo"])
			_append(record, entry, int(deltas[id]))
			Accounts.record_alt_usage(person,record,entry,jobs[n]["lobby"],true,career)
			MatchArchive.record_elo(career,match_id,entry)
			Moderation.record_npc_loss(career,record,entry,result,day)
			if bool(record.get("darknet_contract",false)):
				var services = load("res://scripts/darknet_service.gd")
				entry["elo_delta"]=int(record["elo"])-before_elo
				services.record_npc_match(career,record,str(match_id),int(record["elo"])-before_elo,day,result)
			if day>0: TrainingPlan.observe(person,entry,day)
			if not bool(record.get("darknet_contract",false)):
				MonthlyLadder.record(career,person,id,bool(entry["won"]),day,match_id)
			Activity.record(person,day,0,true)
			Roles.experience(person, str(entry["role"]), 0.45 if bool(entry["won"]) else 0.30)
			Attributes.practice(person, str(result["map"]), str(entry["role"]), float(entry["rating"]), true,"FACEIT",rounds,day)
			Form.update(person, "MATCH", day, float(entry["rating"]), bool(entry["won"]), rounds, true)
			NPCParties.record_ranked(person,1 if bool(entry["won"]) else -1,day)
		Followers.observe(career,result,follower_ranks,day)
		Moderation.observe_anticheat(career,result,day,"background:%d:%s" % [day,result["seed"]])
		Moderation.observe(career, group, report_rows, day, rng, false)
		if day>0: LinkChannels.observe(career,str(match_id),result,persons,day,1080)
		BackgroundIdentity.mark_settled(jobs[n],claimed)
		if not BackgroundReceipt.record(career,receipt,match_id):
			# Settlement already ran. Retain the evidence; never replay it
			# automatically just because the completion proof could not link.
			BackgroundIdentity.preserve(career,jobs[n],result,day,"RECEIPT_WRITE_FAILED")
			push_error("Background match settled but receipt could not link: "+match_id)
		# Publish aggregate credit in the same synchronous slice as the match
		# effects and receipt. A checkpoint between slices must not lose totals.
		var checkpoint: Dictionary = career.get("background_simulation", {})
		checkpoint["maps"] = int(checkpoint.get("maps",0))+1
		checkpoint["rounds"] = int(checkpoint.get("rounds",0))+rounds
		if int(checkpoint.get("last_day",-1))!=day:
			checkpoint["last_maps"]=0
			checkpoint["last_rounds"]=0
		checkpoint["last_day"]=day
		checkpoint["last_maps"]=int(checkpoint.get("last_maps",0))+1
		checkpoint["last_rounds"]=int(checkpoint.get("last_rounds",0))+rounds
		career["background_simulation"]=checkpoint
		if tree!=null and Time.get_ticks_usec()-budget_start>=4000:
			await tree.process_frame
			budget_start = Time.get_ticks_usec()
	var totals: Dictionary = career.get("background_simulation", {})
	if int(totals.get("last_day",-1))!=day:
		totals["last_day"]=day
		totals["last_maps"]=0
		totals["last_rounds"]=0
	if results.size()==jobs.size(): totals["identity_completed_day"]=day
	career["background_simulation"] = totals

static func profile(career: Dictionary, id: String) -> Dictionary:
	if id == "you":
		return player_profile(career)
	if id.begins_with("npc_alt_"):
		return Accounts.npc_profile(career, id)
	var active := RosterLookup.active(career.get("faceit_players",[]),id)
	return Generations.archived(career,id) if active.is_empty() else Accounts.primary_profile(active)

static func rematch(career: Dictionary, previous: Dictionary, respect_schedule: bool = false) -> Dictionary:
	if previous.is_empty() or Injuries.blocked(career,int(career.get("day",1))) or Moderation.banned(career, "you"):
		return {}
	var old_party: Array = previous.get("party_ids", []) if previous.get("party_ids", []) is Array else []
	if not Rules.queue_party_reason(career,old_party).is_empty():
		return {}
	var by_id := {}
	var ranks := {}
	var live := {}
	for id in live_ids(career): live[id]=true
	var table := account_ladder(career)
	for i in range(table.size()):
		by_id[table[i]["id"]] = table[i]
		ranks[table[i]["id"]] = i+1
	var teams := [[], []]
	var used := {}
	for side in range(2):
		for old in previous.get("ours" if side == 0 else "theirs", []):
			var id: String = old["id"]
			var owner := Accounts.owner_id(id)
			if id == "you" and (str(old.get("account_id", Accounts.active_id(career))) != Accounts.active_id(career) or not MatchIdentity.matches_human(career,previous)):
				return {}
			if id!="you" and not Activity.commitment_for(career,id,int(career["day"]),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))).is_empty():
				return {}
			if respect_schedule and id != "you" and not Rules.available(career,id,int(career["day"]),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60))):
				return {}
			if not by_id.has(id) or used.has(owner) or Rules.is_blocked(career, id) or Rules.is_blocked(career, owner) or live.has(owner) or Moderation.banned(career, id):
				return {}
			used[owner] = true
			teams[side].append(by_id[id])
	if teams[0].size() != 5 or teams[1].size() != 5 or not used.has("you"):
		return {}
	if respect_schedule:
		for player in teams[0]+teams[1]:
			if str(player["id"])!="you":
				Activity.recover_break(Accounts.owner(career,str(player["id"])),int(career["day"]),int(career.get("calendar",{}).get("minute",Rules.queue_hour(career)*60)))
	var a := average(teams[0])
	var b := average(teams[1])
	var mixed := Rules.mixed_party(career,old_party)
	var lobby := {"ranked_grief_v1":true,"grief_day":int(career.get("day",1)),"ours": _snapshot(teams[0], ranks), "theirs": _snapshot(teams[1], ranks), "our_avg": a, "enemy_avg": b, "gain": reward(a,b,true,mixed), "loss": reward(a,b,false,mixed), "mixed_party": mixed, "map": previous["map"], "server": "EU CENTRAL", "wide": true, "rematch": true, "party_ids": old_party.duplicate()}
	var party_evidence:=MatchParties.capture(previous,MatchParties.roster_board(previous))
	if not party_evidence.is_empty(): lobby.merge(party_evidence,true)
	MatchIdentity.freeze(career,lobby,teams[0],teams[1])
	Accounts.freeze_alt_motives(career,lobby,int(career.get("day",1)),teams,true)
	return lobby


# Freeze match-relevant data without duplicating long career histories.
static func live_snapshot(p: Dictionary) -> Dictionary:
	var out := {}
	for key in ["id","name","elo","skill","development","condition","preferred_role","role_skills","role_matches","role","role_skill","ct_position","account_buyer","potential_account_buyer","is_alias","respect","npc_category","streamer_pack","npc_occupation","npc_occupation_label_ru","npc_occupation_label_en","performer_schedule_profile","life_preferences","country","matches","population_slot","public_handle","reference_stats","_ac_mode","ranked_psychology","darknet_duo_partner"]:
		if p.has(key):
			var value = p[key]
			out[key] = CombatInputSnapshot.field(key,value)
	out["_ac_mode"]=AntiCheat.mode(p)
	out["_ac_model"]=AntiCheat.EFFECTS_VERSION
	out["dynamic_career"]={"motivation":p.get("dynamic_career",{}).get("motivation",70.0)}
	var life: Dictionary = p.get("career_life",{})
	out["career_life"] = {"club":life.get("club",""),"mix":life.get("mix","")}
	if life.has("club_tier"): out["career_life"]["club_tier"] = life["club_tier"]
	# The history scan is unnecessary for accounts outside the exact public criteria.
	out["potential_smurf"] = Accounts.suspicion_eligible(p) and Accounts.suspected(p,stats(p))
	out["grief_protected"]=RankedGrief.protected_player(p)
	return out

static func live_ids(career: Dictionary) -> Array:
	var ids: Array=[]
	_scan_live_members(career,ids)
	return ids

# One dispatch snapshot, not an availability cache. Preserve both views:
# match assembly checks the presented slots and the queue checks owners.
static var native_live_members:=OS.get_environment("NR_FACEIT_NATIVE_MEMBERS")!="0"

static func live_busy_ids(career: Dictionary,owners: Dictionary) -> Dictionary:
	if native_live_members and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_live_members_v1"):
		var live: Variant=career.get("live_faceit")
		var active: Variant=live.get("active") if live is Dictionary else null
		if active is Array and not active.is_empty():
			var sets: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_live_members_v1",active)
			if sets is Dictionary and sets.get("busy") is Dictionary and sets.get("owners") is Dictionary:
				owners.merge(sets["owners"],true)
				return sets["busy"]
	return _scan_live_members(career,null,owners)

static func _scan_live_members(career: Dictionary,ordered: Variant,owners: Variant=null) -> Dictionary:
	var seen := {}
	var live: Dictionary = career.get("live_faceit", {}) if career.get("live_faceit", {}) is Dictionary else {}
	var games: Variant = live.get("active",[])
	if not games is Array: return seen
	for game in games:
		if not game is Dictionary: continue
		var lobby: Dictionary = game.get("lobby", {}) if game.get("lobby", {}) is Dictionary else {}
		if not lobby.get("ours",[]) is Array or not lobby.get("theirs",[]) is Array:
			continue
		# Preserve side order and alias/owner emission, without allocating a joined array.
		for side in ["ours","theirs"]:
			for p in lobby.get(side,[]):
				if not p is Dictionary or not p.has("id"): continue
				var id := str(p["id"])
				if ordered!=null: ordered.append(id)
				seen[id]=true
				var owner := Accounts.owner_id(id)
				if owner != id and not seen.has(owner):
					if ordered!=null: ordered.append(owner)
					seen[owner]=true
				if owners!=null: owners[owner]=true
	return seen


static func _record_party_social(career: Dictionary, lobby: Dictionary, won: bool, rng: RandomNumberGenerator, by_id: Dictionary, board: Array=[],at: int=-2147483648) -> void:
	# The settlement already indexed the active roster. Reuse it for both
	# social passes, including aliases resolved to their owner.
	var teams := [[],[]]
	for side in range(2):
		for row in lobby.get("ours" if side==0 else "theirs",[]):
			var id := Accounts.owner_id(str(row.get("id","")))
			if by_id.has(id):
				teams[side].append(by_id[id])
	if not teams[0].is_empty() and not teams[1].is_empty():
		Life.social_match(teams[0],teams[1],won,rng,career)
	Life.party_match(career,lobby,won,rng,by_id)
	LFG.finish(career,lobby,won,by_id,board,at)

static func _finish_live_player(person: Dictionary,row: Dictionary,day: int,won: bool,rounds: int,progress: PackedFloat64Array=PackedFloat64Array(),offset: int=-1) -> void:
	if offset>=0:
		Form._update_condition(person,Form.ensure(person),"MATCH",day,float(row.rating),won,rounds,true,480,-1,progress,offset)
	else:
		Form.update(person,"MATCH",day,float(row["rating"]),won,rounds,true)
	NPCParties.record_ranked(person,1 if won else -1,day)

static var live_batch_stats:=OS.get_environment("NR_FACEIT_BATCH_STATS")!="0"
static var live_batch_growth:=OS.get_environment("NR_FACEIT_BATCH_GROWTH")!="0"

static func settle_live(career: Dictionary, result: Dictionary, end_day: int = -1, end_minute: int = -1, roster_index: Dictionary = {},started_at: int=Activity.LifeTime.NONE,metrics: Dictionary={}) -> bool:
	var trace:=not metrics.is_empty()
	var phase:=Time.get_ticks_usec() if trace else 0
	var day := int(career["day"]) if end_day < 0 else end_day
	var minute := int(career.get("calendar",{}).get("minute",0)) if end_minute < 0 else end_minute
	var by_id := roster_index
	if by_id.is_empty():
		by_id={}
		for p in career["faceit_players"]:
			by_id[p["id"]] = p
	if not str(result.get("profile_match_id","")).is_empty() or not Batch._valid_result(result): return false
	var delta := int(result["elo_delta"])
	var teams := [[], []]
	var records := {}
	var lobby: Dictionary = result.get("lobby",{})
	var growth_profiles: Array=[]
	var batch_growth:=live_batch_growth and day>=1 and not bool(career.get("_world_generation_active",false))
	var actual_started_at:=started_at
	if actual_started_at<0: actual_started_at=int(lobby.get("match_start",Activity.LifeTime.NONE))
	if not result.get("scoreboard") is Array or result["scoreboard"].size()!=10: return false
	for row in result["scoreboard"]:
		if not row is Dictionary or not row.get("team") in [0,1]: return false
		var id := str(row.get("id",""))
		var owner := Accounts.owner_id(id)
		if not by_id.has(owner) or not MatchIdentity.matches_npc(career,lobby,id,by_id[owner]): return false
		var record: Dictionary = Accounts.alias_record(career,id) if id!=owner else by_id[owner]
		if record.is_empty() or records.has(owner): return false
		records[owner] = record
		# Paid work and alternate-account disclosure may affect other owners
		# mid-settlement. Preserve their original fully interleaved path.
		if id!=owner or record.get("darknet_contract",false) or record.get("id")!=id: batch_growth=false
		if batch_growth: growth_profiles.append(record)
		teams[int(row["team"])].append(record)
	if teams[0].size()!=5 or teams[1].size()!=5: return false
	if actual_started_at>=0 and result.get("lobby") is Dictionary and not result["lobby"].has("match_start"): result["lobby"]["match_start"]=actual_started_at
	var match_id := MatchArchive.record(career,result,day,end_minute if end_minute>=0 else int(career.get("calendar",{}).get("minute",-1)))
	# No Elo recycling, progress or statistics without a real archived map.
	if match_id.is_empty(): return false
	result["profile_match_id"]=match_id
	var deltas := Balance.npc_deltas(teams[0], teams[1], delta)
	Generations.recycle_win(career,deltas,teams[0] if delta>0 else teams[1])
	var news_card := NewsSnapshot.match_card(result) if result["scoreboard"].any(func(p): return int(p.get("kills",0))>=35) else {}
	var recorded_times:=MatchDate.stamps(career.get("profile_match_archive",{}).get("maps",{}).get(match_id,{}))
	if not news_card.is_empty(): news_card.merge(recorded_times,true)
	var batch_stats:=live_batch_stats and batch_growth and not records.has("you")
	var losses:=Moderation.live_loss_batch(result) if batch_stats else null
	var rounds: int=result["rounds"].size()
	var totals:=Accounts.DetailStats.LiveTotals.new(result)
	# Read-only preparation for ten distinct physical owners. Keep all
	# eventful writes in the original order, including per-map history.
	var progress:=PackedFloat64Array()
	if batch_stats and SimBatch.enabled and SimBatch.clock_batches:
		progress=SimBatch.run(growth_profiles,[SimBatch.PROGRESS,result.scoreboard,deltas,Roles.ROLES,int(result.won),rounds,FLOOR])
	var prepared:=progress.size()==110
	var offset:=-11
	if trace:
		if prepared: metrics["settle_progress_batches"]=int(metrics.get("settle_progress_batches",0))+1
		if batch_stats: metrics["settle_stats_batches"]=int(metrics.get("settle_stats_batches",0))+1
		metrics["settle_archive_us"]=int(metrics.get("settle_archive_us",0))+Time.get_ticks_usec()-phase
		phase=Time.get_ticks_usec()
	for row in result["scoreboard"]:
		var id := str(row["id"])
		var owner := Accounts.owner_id(id)
		var person: Dictionary = by_id[owner]
		var record: Dictionary = records[owner]
		var part:=Time.get_ticks_usec() if trace else 0
		var entry: Dictionary = row.duplicate(true)
		var side_a := int(row["team"]) == 0
		entry["won"] = bool(result["won"]) == side_a
		entry["map"] = result["map"]
		entry["day"] = day
		if actual_started_at>=0 and MatchDate.valid_stamp(actual_started_at): entry["started_at"]=actual_started_at
		entry.merge(recorded_times,true)
		entry["rounds"] = rounds
		entry["overtime_rules_version"] = int(result.get("overtime_rules_version",2))
		entry["score"] = totals.scores[int(row["team"])]
		entry["elo_delta"] = int(deltas.get(id,0))
		entry["profile_match_id"] = match_id
		if bool(career.get("_world_generation_active",false)): entry["generated_history"]=true
		if int(entry.get("kills",0))>=35 and not news_card.is_empty(): entry["news_match"]=news_card
		var before_elo:=int(record["elo"])
		if trace:
			metrics["settle_entry_us"]=int(metrics.get("settle_entry_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		offset+=11
		_append(record, entry, int(deltas.get(id, 0)),totals if batch_stats else null,int(progress[offset+1]) if prepared and progress[offset]==before_elo else -1)
		if trace:
			metrics["settle_stats_us"]=int(metrics.get("settle_stats_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		if not batch_stats: Accounts.record_alt_usage(person,record,entry,lobby,false,career)
		MatchArchive.record_elo(career,match_id,entry)
		Moderation.record_npc_loss(career,record,entry,result,day,losses)
		if bool(record.get("darknet_contract",false)):
			var services = load("res://scripts/darknet_service.gd")
			entry["elo_delta"]=int(record["elo"])-before_elo
			services.record_npc_match(career,record,str(match_id),int(record["elo"])-before_elo,day,result)
		if trace:
			metrics["settle_services_us"]=int(metrics.get("settle_services_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		TrainingPlan.observe(person,entry,day)
		if not bool(record.get("darknet_contract",false)):
			MonthlyLadder.record(career,person,id,bool(entry["won"]),day,match_id)
		if trace:
			metrics["settle_ladder_us"]=int(metrics.get("settle_ladder_us",0))+Time.get_ticks_usec()-part
			part=Time.get_ticks_usec()
		Activity.LifeTime.record_elapsed(person,started_at,Activity.LifeTime.stamp(day,minute),"IN MATCH")
		Activity.record(person,day,minute)
		if prepared:
			var scores: Dictionary=person.role_skills
			for j in Roles.ROLES.size(): scores[Roles.ROLES[j]]=progress[offset+2+j]
			scores[row.role]=snappedf(scores[row.role],0.001)
			person.role_matches[row.role]=int(person.role_matches.get(row.role,0))+1
		else:
			Roles.experience(person, str(row["role"]), 0.45 if bool(entry["won"]) else 0.30)
		if trace:
			metrics["settle_activity_us"]=int(metrics.get("settle_activity_us",0))+Time.get_ticks_usec()-part
		if not batch_growth:
			Attributes.practice(person, str(result["map"]), str(row["role"]), float(row["rating"]), true,"FACEIT",result["rounds"].size(),day)
			_finish_live_player(person,row,day,bool(entry["won"]),result["rounds"].size())
	if batch_growth:
		var board: Array=result["scoreboard"]
		var growth_start:=Time.get_ticks_usec() if trace else 0
		var direct:=Attributes.practice_live_batch(growth_profiles,board,str(result["map"]),result["rounds"].size(),day)
		if trace:
			metrics["settle_growth_us"]=int(metrics.get("settle_growth_us",0))+Time.get_ticks_usec()-growth_start
			if direct: metrics["settle_direct"]=int(metrics.get("settle_direct",0))+1
		var form_start:=Time.get_ticks_usec() if trace else 0
		for index in board.size():
			var row: Dictionary=board[index]
			_finish_live_player(growth_profiles[index],row,day,bool(result["won"])==(int(row["team"])==0),rounds,progress,index*11+7 if prepared else -1)
		if trace: metrics["settle_form_us"]=int(metrics.get("settle_form_us",0))+Time.get_ticks_usec()-form_start
		if trace: metrics["settle_batches"]=int(metrics.get("settle_batches",0))+1
	if trace:
		metrics["settle_players_us"]=int(metrics.get("settle_players_us",0))+Time.get_ticks_usec()-phase
		phase=Time.get_ticks_usec()
	Followers.observe_live(career,result,day)
	if trace:
		metrics["settle_followers_us"]=int(metrics.get("settle_followers_us",0))+Time.get_ticks_usec()-phase
		phase=Time.get_ticks_usec()
	var social_rng := RandomNumberGenerator.new()
	social_rng.seed = int(result.get("seed",day*739391))
	Chemistry.record(career,result,day)
	RankedContacts.record(career,result,day)
	_record_party_social(career,result.get("lobby",{}),bool(result["won"]),social_rng,by_id,result.get("scoreboard",[]),Queue.stamp(day,minute))
	Moderation.observe_result(career, result, false, day)
	LinkChannels.observe(career,str(match_id),result,by_id,day,minute)
	if trace: metrics["settle_social_us"]=int(metrics.get("settle_social_us",0))+Time.get_ticks_usec()-phase
	return true
