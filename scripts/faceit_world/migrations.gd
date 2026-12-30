extends "res://scripts/faceit_world/common.gd"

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

static func _migrate_club_profiles(c: Dictionary) -> void:
	if c.get("club_profiles_v1",false): return
	var retired: Dictionary=c.get("npc_generations",{}).get("retired",{})
	for group in [c.get("faceit_players",[]),retired.values()]:
		for p in group:
			if not p is Dictionary: continue
			Attributes.calibrate_pro_specialty(p,p.get("development",{}),false)
			if not p.has("retired_day"):
				Nicknames.sync_club_category(p,str(p.get("career_life",{}).get("club","")))
	c["club_profiles_v1"]=true

static func _repair_initial_roles(c: Dictionary) -> void:
	_migrate_club_profiles(c)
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
	if id in Streamers.REMOVED_MEDIA_IDS: return Generations.newcomer(c,slot,int(c.get("day",1)),recovery)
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
