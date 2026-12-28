extends "res://scripts/player_attributes/common.gd"

static func _scream_prime_birth_day() -> int:
	var timestamp := Time.get_unix_time_from_datetime_dict({"year":2003,"month":7,"day":2,"hour":0,"minute":0,"second":0})
	return 1+roundi(float(timestamp-EPOCH)/86400.0)

static func _scream_prime_identity(identity: String) -> bool:
	var id := identity
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()>=4: id="npc_"+parts[2]
	return id=="npc_0319"

static func _apply_scream_prime(profile: Dictionary,data: Dictionary,identity: String) -> void:
	var id := identity if not identity.is_empty() else str(profile.get("id",""))
	if not _scream_prime_identity(id) or int(data.get("scream_prime_version",0))>=3:
		return
	var attrs: Dictionary=data.get("attributes",{}) if data.get("attributes",{}) is Dictionary else {}
	var caps: Dictionary=data.get("attribute_caps",{}) if data.get("attribute_caps",{}) is Dictionary else {}
	var keys: Array=MECHANICS+MENTAL
	for i in range(keys.size()):
		var key: String=keys[i]
		# This version is an intentional baseline rebalance, not a growth bonus.
		attrs[key]=SCREAM_PRIME_START[i]
		caps[key]=SCREAM_PRIME_CAPS[i]
	data["attributes"]=attrs
	data["attribute_caps"]=caps
	data["potential"]=92.0
	data["consistency"]=80.0
	data["talent_class"]="TALENT"
	var maps: Dictionary=data.get("maps",{}) if data.get("maps",{}) is Dictionary else {}
	for map_name in SCREAM_PRIME_MAPS:
		maps[map_name]=maxf(float(maps.get(map_name,0.0)),float(SCREAM_PRIME_MAPS[map_name]))
	data["maps"]=maps
	data["peak_age"]=23
	data["peak_reached_age"]=23
	data["start_ceiling"]=92.0
	data["birth_day"]=_scream_prime_birth_day()
	data["birth_reference_quality"]="SIMULATED PRIME AGE"
	data["scream_prime_version"]=3
	data["reference_profile_version"]=3
	data["real_profile_v1"]=true
	var life: Dictionary=profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
	if not life.is_empty():
		life["birth_day"]=int(data["birth_day"])
		profile["career_life"]=life
	var role_scores: Dictionary=profile.get("role_skills",{}) if profile.get("role_skills",{}) is Dictionary else {}
	var prime_roles := {"RIFLER":88.0,"ENTRY":84.0,"SUPPORT":60.0,"AWP":28.0,"IGL":58.0}
	for role in prime_roles:
		role_scores[role]=maxf(float(role_scores.get(role,0.0)),float(prime_roles[role]))
	profile["role_skills"]=role_scores
	profile["preferred_role"]="RIFLER"
	profile["npc_category"]="PRO"
	var age_day := maxi(1,int(data.get("age_day",profile.get("day",1))))
	_refresh_age(data,age_day,false,true)
	data["peak_ovr"]=overall(data)
	profile["skill"]=overall(data)

static func _bounded(value: float) -> float:
	return snappedf(clampf(value, 0.0, 100.0), 0.1)

# The displayed maximum for calibrated elite/rookie profiles is the actual
# attainable mean of the ten attributes, not the largest individual cap.
static func peak_capacity(data: Dictionary) -> float:
	if not bool(data.get("generation_caps_v2",false)) and not bool(data.get("elite_ceiling_v1",false)):
		return float(data["potential"])
	var sum := 0.0
	for key in MECHANICS+MENTAL:
		sum+=minf(float(data["potential"]),attribute_limit(data,key))
	return snappedf(sum/10.0,0.1)

static func _native_age_noop_available() -> bool:
	# PlayerAttributes can be preloaded before the extensions register. Only
	# resolve and cache the capability at the first eligible NPC read.
	if _native_age_noop_capability<0:
		_native_age_noop_capability=int(ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"age_numeric_noop_v1"))
	return _native_age_noop_capability==1

static func _can_skip_age_numeric(profile: Dictionary, data: Dictionary, day: int) -> bool:
	if not native_age_noop_enabled or day<1 or TALENT_VERSION!=4 or AgeModel.VERSION!=3 or ProGame.DISTRIBUTION_VERSION!=3:
		return false
	var id: Variant=profile.get("id")
	var alias: Variant=profile.get("is_alias",false)
	if not id is String or not alias is bool or alias or profile.has("generation_v2") or profile.has("debut_day"):
		return false
	if Streamers.seed_slot(id)<0 or Special.is_identity(id) or _scream_prime_identity(id):
		return false
	var kind: Variant=data.get("talent_class")
	if not kind is String or not NPC_LIMITS.has(kind) or (AthleteLife.DATA.has(id) and kind!="TALENT"):
		return false
	# V1 proves types, bounds, writable containers and the input to the
	# eager float(profile.skill). Unrecognized data must still run stock.
	return _native_age_noop_available() and ClassDB.class_call_static(&"NRNativeCoreV1",&"age_numeric_noop_v1",profile,day)==true

static func _npc_read_day(profile: Dictionary, data: Dictionary) -> int:
	if profile.has("day") or OS.get_thread_caller_id()!=OS.get_main_thread_id(): return 0
	var day: Variant=data.get("age_day")
	if day is int: return day
	# JSON may restore a whole day as a float. Use it for the proof
	# without changing its type in the save or accepting a fraction.
	if day is float and day>=1.0 and day<=1000000.0 and day==floorf(day): return int(day)
	return 0

# Only for an immediate second read after ensure() within a single call.
# The caller must not run practice or alter any development field in between.
static func can_reuse_normalized_npc(profile: Dictionary, data: Dictionary) -> bool:
	var day:=_npc_read_day(profile,data)
	return day>0 and is_same(profile.get("development"),data) and _can_skip_age_numeric(profile,data,day)

# Lazy migration keeps old save files, old tests and standalone lineups compatible.
static func ensure(profile: Dictionary, identity: String = "", refresh_age: bool = true, defer_sample: bool = false, daily_age_day: int = 0) -> Dictionary:
	var raw: Variant=profile.get("development")
	var existing: Dictionary=raw if raw is Dictionary else {}
	if not existing.is_empty():
		# AIM, DM and FACEIT repeatedly normalize the same physical NPC in a
		# single day. Prove the current numbers on each read, including after
		# practice. Never share a verdict or the capability probe with workers.
		var check_day:=daily_age_day
		if check_day==0 and refresh_age and identity.is_empty():
			check_day=_npc_read_day(profile,existing)
		var numeric_complete := check_day>0 and _can_skip_age_numeric(profile,existing,check_day)
		if not numeric_complete:
			var base := clampf(float(profile.get("skill",34.0)),0.0,100.0)
			for group in ["attributes","maps"]:
				var raw_values: Variant=existing.get(group)
				var values: Dictionary=raw_values if raw_values is Dictionary else {}
				var keys: Array = MECHANICS+MENTAL if group=="attributes" else MAPS
				for key in keys:
					if not _finite_number(values.get(key)):
						values[key] = base
					else:
						values[key] = clampf(float(values[key]),0.0,100.0)
				existing[group] = values
			for key in ["potential","consistency","age"]:
				if not _finite_number(existing.get(key)):
					existing[key] = 60.0 if key=="consistency" else (20 if key=="age" else maxf(base,70.0))
			_talent_schema(existing, profile, identity)
		_age_schema(existing, profile, identity, numeric_complete)
		_apply_reference_birth(existing,profile,identity)
		ElitePotential.apply(existing,identity if not identity.is_empty() else str(profile.get("id","you")),MECHANICS+MENTAL,false,profile.has("debut_day") and not profile.has("generation_v2"))
		var verified_npc := numeric_complete and identity.is_empty() and not profile.has("day")
		if not verified_npc: _apply_scream_prime(profile,existing,identity)
		if refresh_age and profile.has("day"):
			_refresh_age(existing, int(profile["day"]))
		_migrate_signature_progress(profile,existing,identity)
		# V1 excludes the authored prime profile and verifies the current
		# distribution version and canonical float XP in [0,1200].
		if not verified_npc: ProGame.ensure(profile,existing,identity)
		var current_ovr := overall(existing)
		profile["skill"] = current_ovr
		# A synchronous LIVE practice writes this exact date after the gain.
		# Missing/legacy diaries must still be inserted before the practice
		# ledger, preserving dictionary order as well as serialized values.
		if not defer_sample or int(existing.get("history_version",0))!=1 or not existing.get("history_v1") is Array:
			var target_day := int(profile.get("day",existing.get("age_day",1)))
			if not verified_npc or not _same_verified_sample(existing,target_day,current_ovr):
				record_history(profile,target_day)
		return existing
	var base := clampf(float(profile.get("skill", 34.0)), 0.0, 100.0)
	var id := identity if not identity.is_empty() else str(profile.get("id", "you"))
	var rng := RandomNumberGenerator.new()
	rng.seed = str(profile.get("generation_v2",{}).get("seed",id)).hash()
	var attributes := {}
	var keys: Array = MECHANICS + MENTAL
	# Paired offsets retain the old OVR exactly (even at the bounds).
	for i in range(0, keys.size(), 2):
		var offset := rng.randf_range(-10.0, 10.0) if id != "you" else rng.randf_range(-5.0, 5.0)
		var limit := minf(base, 100.0 - base)
		offset = clampf(offset, -limit, limit)
		attributes[keys[i]] = _bounded(base + offset)
		attributes[keys[i+1]] = _bounded(base - offset)
	if profile.get("generation_v2") is Dictionary:
		GenerationBlueprint.specialize_start(attributes,profile["generation_v2"],keys)
	var maps := {}
	for map_name in MAPS:
		maps[map_name] = _bounded(base + rng.randf_range(-15.0, 15.0))
	var data := {"attributes": attributes, "maps": maps, "potential": maxf(base, MAX_OVR if id == "you" else rng.randf_range(maxf(55.0, base), 100.0)), "consistency": _bounded(rng.randf_range(35.0, 90.0)), "age": START_AGE if id == "you" else rng.randi_range(16 if base < 65.0 else 20, 32)}
	profile["development"] = data
	_talent_schema(data, profile, identity)
	_age_schema(data, profile, identity)
	_apply_reference_birth(data,profile,identity)
	ElitePotential.apply(data,id,keys,true,profile.has("debut_day") and not profile.has("generation_v2"))
	calibrate_pro_specialty(profile,data,true)
	_apply_scream_prime(profile,data,identity)
	_record_peak(data)
	_migrate_signature_progress(profile,data,identity)
	ProGame.ensure(profile,data,identity)
	profile["skill"] = overall(data)
	record_history(profile,int(profile.get("day",data.get("age_day",1))))
	return data

# The calendar is authoritative. Migrate the former static age without resetting skills.
static func _age_schema(data: Dictionary, profile: Dictionary, identity: String, numeric_complete: bool = false) -> void:
	if bool(data.get("age_model_v1", false)):
		var complete := true
		if not numeric_complete:
			for key in ["birth_day", "age_day", "training_sessions", "training_units", "training_start_day", "peak_age", "peak_ovr", "peak_reached_age", "start_ceiling", "age_exact"]:
				if not _finite_number(data.get(key)):
					complete = false
		if complete and data.get("is_player") is bool:
			if data["is_player"] and not data.has("player_start_day"):
				CreationBirth.migrate_player(profile,data)
			# Retain the saved individual peak and exact last processed date.
			data["age_model_version"]=AgeModel.VERSION
			return
	var id := identity if not identity.is_empty() else str(profile.get("id", "you"))
	var player := id == "you"
	var day := maxi(1, int(profile.get("day", 1)))
	if player: CreationBirth.migrate_player(profile,data)
	var rng := RandomNumberGenerator.new()
	rng.seed = (id + "/birthday").hash()
	# Migration only restores these five numeric fields. Do not copy the
	# full development diary, per-map history or practice ledger.
	var preserved := {}
	for key in ["birth_day", "peak_age", "peak_ovr", "peak_reached_age", "start_ceiling"]:
		var value: Variant=data.get(key)
		if _finite_number(value): preserved[key]=value
	var birth_day: int
	if player:
		birth_day = int(preserved["birth_day"]) if preserved.has("birth_day") else CreationBirth.resolved_day(null,CreationBirth.player_start_day(profile))
	else:
		var old_age := clampi(int(data.get("age", 21)), 16, 40)
		var life: Dictionary = profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
		var fallback_birth := 1 - roundi(old_age*YEAR_DAYS) - rng.randi_range(2,350)
		var stored_birth: Variant = life.get("birth_day",fallback_birth)
		birth_day = int(stored_birth) if _finite_number(stored_birth) else fallback_birth
	data["age_model_v1"] = true
	data["age_model_version"] = AgeModel.VERSION
	data["is_player"] = player
	data["birth_day"] = birth_day
	data["age_day"] = day
	data["training_sessions"] = int(data.get("training_sessions", 0)) if data.get("training_sessions", 0) is int or data.get("training_sessions", 0) is float else 0
	data["training_units"] = float(data.get("training_units", 0.0)) if data.get("training_units", 0.0) is int or data.get("training_units", 0.0) is float else 0.0
	data["training_start_day"] = int(data.get("training_start_day", day)) if data.get("training_start_day", day) is int or data.get("training_start_day", day) is float else day
	data["peak_age"] = 26 if Special.is_identity(id) else rng.randi_range(22, 25)
	data["peak_ovr"] = overall(data)
	data["peak_reached_age"] = -1
	var initial := 52.0
	for key in MECHANICS + MENTAL:
		initial = maxf(initial, float(data["attributes"][key]) + 2.0)
	data["start_ceiling"] = minf(98.4, initial)
	# The talent model owns potential. Age initialization must not overwrite it.
	for key in preserved: data[key]=preserved[key]
	_refresh_age(data, day, false, true)

# Correct existing age data without retroactive decay, rating or skill changes.
# This migration is identity-specific and idempotent.
static func _apply_reference_birth(data: Dictionary, profile: Dictionary, identity: String) -> void:
	var id := identity if not identity.is_empty() else str(profile.get("id","you"))
	if bool(data["is_player"]) or profile.has("debut_day"):
		return
	if id in Birthdays.UNKNOWN:
		data["birth_reference_quality"] = "UNVERIFIED AGE"
		return
	if not Birthdays.DATES.has(id):
		return
	var reference := str(Birthdays.DATES[id])
	var effective_birth_day := Birthdays.birth_day(id,EPOCH)
	if id=="npc_0319": effective_birth_day = _scream_prime_birth_day()
	if str(data.get("birth_reference_v1","")) == reference and int(data["birth_day"])==effective_birth_day:
		return
	data["birth_reference_v1"] = reference
	data["birth_reference_quality"] = "SIMULATED PRIME AGE" if id=="npc_0319" else ("ESTIMATED AGE" if id in Birthdays.ESTIMATED else "PUBLIC BIRTH DATE")
	data["birth_day"] = effective_birth_day
	var life: Dictionary = profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
	if not life.is_empty():
		life["birth_day"] = data["birth_day"]
	_refresh_age(data,int(data["age_day"]),false,true)

# One read-only conversion of the current date per population pass.
# Birth dates remain individual; a different requested day always falls back.
class AgeDate:
	var day: int
	var parts: Dictionary

static func age_date(day: int) -> AgeDate:
	var stamp:=AgeDate.new()
	stamp.day=day
	stamp.parts=_date(day)
	stamp.parts.make_read_only()
	return stamp

static func age_on_day(data: Dictionary, day: int, today_hint: AgeDate=null) -> int:
	var birth := _date(int(data["birth_day"]))
	var today := today_hint.parts if today_hint!=null and today_hint.day==day else _date(day)
	return Dates.completed_years(birth,today)

static func _date(day: int) -> Dictionary:
	return Dates.date(day)

static func is_birthday(data: Dictionary, day: int) -> bool:
	return Dates.is_anniversary(_date(int(data["birth_day"])),_date(day))

static func apply_initial_player_birth(profile: Dictionary, birth_day: int, start_day: int) -> bool:
	# The world worker calls this once, after NPC history and before handing off
	# a newly created career. This is not a migration or a character editor.
	if not bool(profile.get("_world_generation_active",false)) or str(profile.get("id","you"))!="you" or bool(profile.get("is_alias",false)):
		return false
	if int(profile.get("day",0))!=start_day or int(profile.get("matches",0))!=0 or not CreationBirth.valid_day(birth_day,start_day):
		return false
	var data: Variant = profile.get("development")
	if not data is Dictionary or not bool(data.get("is_player",false)) or not data.has("birth_day"):
		return false
	data["birth_day"]=birth_day
	data["player_start_day"]=start_day
	data["training_start_day"]=start_day
	_refresh_age(data,start_day,false,true)
	# Existing snapshots came from the absent player's default during world
	# history; none are lived days for this newly created character.
	data["history_v1"]=[]
	data["history_version"]=1
	record_history(profile,start_day)
	return true

# Return the exact OVR already calculated while updating the peak. A
# skipped refresh has no such value; the caller can use the normal path.
static func _refresh_age(data: Dictionary, day: int, decay: bool = true, force: bool = false, today_hint: AgeDate=null) -> float:
	var previous_day := int(data.get("age_day", day))
	if not force and day <= previous_day:
		return -1.0
	var today := today_hint.parts if today_hint!=null and today_hint.day==day else _date(day)
	var exact := Dates.exact_years(_date(int(data["birth_day"])),day,today)
	var previous_exact := float(data.get("age_exact", exact))
	data["age"] = floori(exact)
	data["age_exact"] = exact
	data["age_day"] = day
	if decay: AgeModel.decay(data,previous_exact,exact,MECHANICS,MENTAL)
	return _record_peak(data)

static func sync_age(profile: Dictionary, day: int, decay: bool = true, today_hint: AgeDate=null) -> Dictionary:
	# Explicit synchronization owns the elapsed interval; ensure must not
	# advance a profile with a day field before the requested decay flag.
	var daily_age_day := day if decay and today_hint!=null and today_hint.day==day else 0
	var data := ensure(profile,"",false,false,daily_age_day)
	var life: Dictionary = profile.get("career_life", {})
	var refreshed_ovr: float
	if life.has("birth_day") and int(life["birth_day"]) != int(data["birth_day"]):
		data["birth_day"] = int(life["birth_day"])
		refreshed_ovr=_refresh_age(data,day,false,true,today_hint)
	else:
		refreshed_ovr=_refresh_age(data,day,decay,false,today_hint)
	if Special.is_identity(str(profile.get("id",""))) and not profile.has("retired_day"):
		var elapsed:=mini(Special.ARC_DAYS,Special.arc_elapsed(profile,day))
		if elapsed>int(data.get("arthas_arc_elapsed",-1)):
			var values:=Special.arc_attributes(elapsed)
			var keys: Array=MECHANICS+MENTAL
			for i in range(keys.size()):
				data["attributes"][keys[i]]=values[i]
				data["attribute_caps"][keys[i]]=values[i]
			data["arthas_arc_elapsed"]=elapsed
			refreshed_ovr=_record_peak(data)
			if elapsed>=Special.PEAK_DAY and int(data.get("peak_reached_age",-1))<0:
				data["peak_reached_age"]=int(data["age"])
				data["peak_age"]=int(data["age"])
	profile["skill"] = refreshed_ovr if refreshed_ovr>=0.0 else overall(data)
	record_history(profile,day)
	# Return the exact normalized object so daily callers do not immediately
	# run the full schema/migration pass a second time for the same player.
	return data

static func training_pace(data: Dictionary) -> float:
	var days := maxi(90, int(data["age_day"]) - int(data["training_start_day"]) + 1)
	return float(data["training_units"]) / float(days)

static func history_snapshot(data: Dictionary, day: int) -> Dictionary:
	var attributes: Variant=data.get("attributes")
	var maps: Variant=data.get("maps")
	if not attributes is Dictionary or not maps is Dictionary: return {}
	var attribute_values: Dictionary = {}
	var map_values: Dictionary = {}
	var keys: Array = MECHANICS+MENTAL
	var total := 0.0
	for key in keys:
		var value: Variant = attributes.get(key)
		if not _finite_number(value):
			return {}
		var bounded := clampf(float(value),0.0,100.0)
		attribute_values[key] = bounded
		total += bounded
	for key in MAPS:
		var map_value: Variant = maps.get(key)
		if not _finite_number(map_value):
			return {}
		map_values[key] = clampf(float(map_value),0.0,100.0)
	var current_ovr := snappedf(total / maxf(1.0,keys.size()),0.1)
	return _history_sample(data,day,current_ovr,attribute_values,map_values)

# Native proof establishes the exact shape and canonical float range of
# both live blocks. Borrow them only for a full equality check, never for
# storage. A changed field, late correction or migration still goes through
# record_history with independent, ordered copies.
static func _same_verified_sample(data: Dictionary, day: int, current_ovr: float) -> bool:
	if NpcPages.packed(data) and day<=data[NpcPages.FIELD][-1].day[-1]: return false
	var last: Variant=data["history_v1"][-1]
	if not last is Dictionary or int(last.get("day",-1))!=day: return false
	return last==_history_sample(data,day,current_ovr,data["attributes"],data["maps"])

static func _history_sample(data: Dictionary, day: int, current_ovr: float, attribute_values: Dictionary, map_values: Dictionary) -> Dictionary:
	var sample: Dictionary[String,Variant] = {
		"day":maxi(1,day),
		"ovr":current_ovr,
		"age":maxi(0,int(data.get("age",0))),
		"potential":peak_capacity(data),
		"consistency":clampf(float(data.get("consistency",60.0)),0.0,100.0),
		"age_ceiling":age_ceiling(data),
		"peak_age":maxi(0,int(data.get("peak_age",0))),
		"peak_ovr":clampf(float(data.get("peak_ovr",current_ovr)),0.0,99.0),
		"training_sessions":maxi(0,int(data.get("training_sessions",0))),
		"training_pace":training_pace(data),
		"pro_game_xp":maxf(0.0,float(data.get("pro_game_xp",0.0))),
		"attributes":attribute_values,
		"maps":map_values
	}
	return sample

static func _normalize_history(data: Dictionary) -> Array:
	NpcPages.expand(data,"history_v1")
	var raw: Variant = data.get("history_v1",[])
	var rows: Array = []
	if raw is Array:
		for candidate in raw:
			if not candidate is Dictionary:
				continue
			var attributes: Variant = candidate.get("attributes",{})
			var maps: Variant = candidate.get("maps",{})
			if not attributes is Dictionary or not maps is Dictionary:
				continue
			var valid := true
			for key in ["day","ovr","age","potential","consistency","age_ceiling","peak_age","peak_ovr","training_sessions","training_pace","pro_game_xp"]:
				if not _finite_number(candidate.get(key)):
					valid = false
					break
			if not valid or int(candidate["day"])<1:
				continue
			for key in MECHANICS+MENTAL:
				if not _finite_number(attributes.get(key)):
					valid = false
					break
			if not valid:
				continue
			for key in MAPS:
				if not _finite_number(maps.get(key)):
					valid = false
					break
			if not valid:
				continue
			var row := {
				"day":int(candidate["day"]),
				"ovr":clampf(float(candidate["ovr"]),0.0,99.0),
				"age":maxi(0,int(candidate["age"])),
				"potential":clampf(float(candidate["potential"]),0.0,99.0),
				"consistency":clampf(float(candidate["consistency"]),0.0,100.0),
				"age_ceiling":clampf(float(candidate["age_ceiling"]),0.0,99.0),
				"peak_age":maxi(0,int(candidate["peak_age"])),
				"peak_ovr":clampf(float(candidate["peak_ovr"]),0.0,99.0),
				"training_sessions":maxi(0,int(candidate["training_sessions"])),
				"training_pace":maxf(0.0,float(candidate["training_pace"])),
				"pro_game_xp":maxf(0.0,float(candidate["pro_game_xp"])),
				"attributes":{},
				"maps":{}
			}
			for key in MECHANICS+MENTAL:
				row["attributes"][key]=clampf(float(attributes[key]),0.0,100.0)
			for key in MAPS:
				row["maps"][key]=clampf(float(maps[key]),0.0,100.0)
			# A chronological archive need not rescan every previous day.
			# Equal and out-of-order dates keep the legacy last-valid-row rule.
			if rows.is_empty() or int(row["day"])>int(rows.back()["day"]):
				rows.append(row)
				continue
			var inserted := false
			for index in range(rows.size()):
				if int(rows[index]["day"])==int(row["day"]):
					rows[index]=row
					inserted=true
					break
				if int(rows[index]["day"])>int(row["day"]):
					rows.insert(index,row)
					inserted=true
					break
			if not inserted:
				rows.append(row)
	data["history_v1"]=rows
	data["history_version"]=1
	return rows

# Stores a compact daily development record for every persistent player and NPC profile.
# History is complete for newly recorded days; no arbitrary age limit is applied.
static func record_history(profile: Dictionary, day: int = -1) -> void:
	# Every persistent profile receives its own development timeline, including NPCs.
	var value: Variant = profile.get("development")
	if not value is Dictionary or value.is_empty():
		return
	var data: Dictionary = value
	var target_day := maxi(1,day if day>0 else int(profile.get("day",data.get("age_day",1))))
	var snapshot := history_snapshot(data,target_day)
	if snapshot.is_empty():
		return
	# A late correction may replace an archived day or insert a missing
	# one. Thaw only this profile, then use the usual ordered insertion.
	if NpcPages.packed(data) and target_day<=data[NpcPages.FIELD][-1].day[-1]:
		NpcPages.expand(data,"history_v1")
	var history: Array = data["history_v1"] if int(data.get("history_version",0))==1 and data.get("history_v1") is Array else _normalize_history(data)
	# NPC growth is settled by replacing complete daily rows. Intern only
	# identical, immutable numeric blocks in adjacent newly created snapshots.
	# Never freeze caller-owned live stats or editable rows restored from disk.
	if str(profile.get("id","")).begins_with("npc_"):
		var prior: Variant=history.back() if not history.is_empty() else null
		for field in ["attributes","maps"]:
			var block: Dictionary=snapshot[field]
			var old: Variant=prior.get(field) if prior is Dictionary else null
			if old is Dictionary and old.is_read_only() and old==block:
				snapshot[field]=old
			else:
				block.make_read_only()
		snapshot.make_read_only()
	# Normal simulation advances chronologically: append in O(1). Only late
	# settlements need a backwards insertion search to preserve sorted history.
	if history.is_empty():
		history.append(snapshot)
	else:
		var last: Variant=history[history.size()-1]
		var last_day:=int(last.get("day",-1)) if last is Dictionary else -1
		if last_day<target_day:
			history.append(snapshot)
		elif last_day==target_day:
			if last==snapshot: return
			history[history.size()-1]=snapshot
		else:
			var inserted:=false
			for index in range(history.size()-1,-1,-1):
				var entry: Variant=history[index]
				if not entry is Dictionary: continue
				var existing_day:=int(entry.get("day",-1))
				if existing_day==target_day:
					if entry==snapshot: return
					history[index]=snapshot
					inserted=true
					break
				if existing_day<target_day:
					history.insert(index+1,snapshot)
					inserted=true
					break
			if not inserted: history.push_front(snapshot)
	data["history_v1"]=history
	data["history_version"]=1

static func history_at(data: Dictionary, day: int) -> Dictionary:
	if NpcPages.packed(data) and day<=data[NpcPages.FIELD][-1].day[-1]:
		var archived:=NpcPages.growth_at(data,day)
		return history_snapshot_from_entry(archived) if not archived.is_empty() else {}
	var rows: Variant = data.get("history_v1",[])
	if not rows is Array:
		return {}
	# history_v1 is kept sorted; binary search remains fast as careers grow.
	var low:=0
	var high: int=rows.size()-1
	while low<=high:
		var middle: int=int((low+high)/2)
		var entry: Variant=rows[middle]
		if not entry is Dictionary: return {}
		var entry_day:=int(entry.get("day",-1))
		if entry_day==day: return history_snapshot_from_entry(entry)
		if entry_day<day: low=middle+1
		else: high=middle-1
	return {}

static func history_snapshot_from_entry(entry: Dictionary) -> Dictionary:
	var attributes: Variant = entry.get("attributes",{})
	var maps: Variant = entry.get("maps",{})
	if not attributes is Dictionary or not maps is Dictionary:
		return {}
	for key in MECHANICS+MENTAL:
		if not _finite_number(attributes.get(key)):
			return {}
	for key in MAPS:
		if not _finite_number(maps.get(key)):
			return {}
	for key in ["day","ovr","age","potential","consistency","age_ceiling","peak_age","peak_ovr","training_sessions","training_pace","pro_game_xp"]:
		if not _finite_number(entry.get(key)):
			return {}
	return entry.duplicate(true)

static func age_ceiling(data: Dictionary) -> float:
	# The authored career arc is a historical character rule, not a controller rule.
	if bool(data.get("evil_arthas_v1",false)) and int(data.get("arthas_arc_elapsed",0))<Special.ARC_DAYS:
		return 97.0
	return AgeModel.ceiling(data)

static func _record_peak(data: Dictionary) -> float:
	var current := overall(data)
	data["peak_ovr"] = maxf(float(data.get("peak_ovr", current)), current)
	# Reaching the personal mature capacity is an earned milestone. It never
	# moves the biological peak or assumes every participant can reach 99.
	if bool(data.get("evil_arthas_v1",false)) or int(data.get("peak_reached_age",-1))>=0 or int(data["age"])<int(data["peak_age"]):
		return current
	if current>=peak_capacity(data):
		data["peak_reached_age"]=int(data["age"])
	return current
