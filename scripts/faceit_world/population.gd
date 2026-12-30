extends "res://scripts/faceit_world/common.gd"

const Migrations = preload("res://scripts/faceit_world/migrations.gd")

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
	var old_size:=players.size()-extra_rows.size()
	if old_size>=BASE_POPULATION and old_size<POPULATION:
		# Preserve returned pros and staff at the tail while adding new catalog slots.
		if not _ordered_prefix(players,career).is_empty() and players.slice(old_size)==extra_rows:
			players.resize(old_size)
			career["faceit_players"] = players
			for slot in range(old_size,POPULATION):
				var added := Generations.newcomer(career,slot,int(career.get("day",1))) if Generations.retired(career,Streamers.identity(slot)) else Migrations._streamer(career,slot)
				LinkConnections.initialize_npc(added)
				players.append(added)
				if not bool(added.get("cs2_media_guest_v1",false)) and (Special.is_identity(str(added["id"])) or Streamers.roster_profile(str(added["id"])).has("legend_stats") or (slot>=PRE_EXPANSION_POPULATION and (str(added["id"])==Streamers.seed_identity(slot) or Streamers.seed_identity(slot) in Streamers.REMOVED_MEDIA_IDS))):
					var account_state := Accounts.state(career)
					account_state["minted_elo"]=int(account_state.get("minted_elo",0))+int(added["elo"])
				Chronicle.observe(added,int(career.get("day",1)),true)
			for extra in extra_rows:
				extra.population_slot=players.size()
				players.append(extra)
			career["streamer_expansion_v1"] = true
			career["roster_expansion_v1"] = true
	var intact := players.size() == expected_size
	if intact and (not extra_rows.is_empty() or not bool(career.get("population_schema_v4", false))):
		intact=roster_complete(players,career)
	if intact:
		Migrations._migrate_streamer_metadata(career)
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
				if career.get("living_world") is Dictionary:
					career["living_world"].erase("startup_schema_v3")
				if career.get("club_market") is Dictionary:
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
		Migrations._migrate_reference_ages(career)
		Migrations._migrate_pro_distribution(career)
		if not bool(career.get("signature_progress_migrated_v1",false)):
			for p in players:
				if Nicknames.GENIUSES.has(str(p["id"])): Attributes.ensure(p)
			career["signature_progress_migrated_v1"]=true
		Migrations._repair_initial_roles(career)
		Migrations._rebalance_existing(career)
		Migrations._seed_account_buyers(career, false)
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
		Migrations._calibrate_malr1ne(career)
		Migrations._migrate_npc_sleep(career)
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
			generated.append(Migrations._streamer(career,slot,recovery))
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
	Migrations._migrate_streamer_metadata(career)
	Life.ensure(career)
	career["talent_balance_v4"] = true
	career["age_model_migrated"] = true
	Migrations._migrate_reference_ages(career)
	Migrations._migrate_pro_distribution(career)
	var fresh_world := previous.is_empty() and int(career.get("day", 1)) == 1 and int(career.get("matches", 0)) == 0 and not bool(career.get("account_buyers_initialized", false))
	if progress.is_valid():
		progress.call("accounts", 0, 0, 0)
	if fresh_world:
		career["elo_balance_v2"] = true
	else:
		Migrations._rebalance_existing(career)
	Migrations._repair_initial_roles(career)
	Migrations._seed_account_buyers(career, fresh_world)
	Accounts.ensure_npcs(career)
	# Roles, actual club rosters and account UIDs are available only now.
	for person in career["faceit_players"]: LinkConnections.initialize_npc(person)
	career["link_npc_connections_v1"]=true
	career["link_public_roles_v2"]=true
	LinkConnections.sync_pro_connections(career)
	career["link_pro_roster_connections_v2"]=true
	Generations.remove_catalog_media(career,int(career.get("day",1)))
	Migrations._calibrate_malr1ne(career)
	if fresh_world and generate_legacy_history:
		Prehistory.generate(career, progress)
		Respect.refresh_ladder(career)
	Migrations._migrate_npc_sleep(career)
	for p in career["faceit_players"]: Chronicle.observe(p,int(career.get("day",1)),true)
	career["chronicle_v1"] = true
	Generations.restore_public_careers(career,int(career.get("day",1)))
	LinkConnections.sync_pro_connections(career)
	career["casual_retirement_migration_v2"]=true
	career["casual_retirement_migration_v3"]=true
	Generations.enforce_pro_age_limit(career,int(career.get("day",1)))
	career["pro_age_limit_v1"]=true
	AntiCheat.initialize(career)
