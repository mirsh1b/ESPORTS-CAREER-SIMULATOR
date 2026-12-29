extends "res://scripts/player_attributes/common.gd"

const Age = preload("res://scripts/player_attributes/age.gd")
const Growth = preload("res://scripts/player_attributes/growth.gd")

const AgeDate = Age.AgeDate

# Apply an explicitly versioned real-player calibration to legacy saves without resetting earned progress.
static func apply_reference_profile_upgrade(profile: Dictionary) -> bool:
	var raw_id := str(profile.get("id",""))
	var id := raw_id
	if id.begins_with("npc_alt_"):
		var parts := id.split("_")
		if parts.size()>=4:
			id = "npc_"+parts[2]
	var reference: Dictionary = Nicknames.REAL_PROFILES.get(id,{})
	var version := int(reference.get("profile_version",0))
	if version<=0:
		return false
	var category := str(reference.get("category",""))
	if not category.is_empty():
		profile["npc_category"] = category
		var slot_text := id.trim_prefix("npc_")
		if slot_text.is_valid_int() and category in ["PRO","COMPETITIVE","VETERAN","STREAMER"]:
			profile["public_handle"] = Nicknames.for_index(int(slot_text))
	var data: Dictionary = Age.ensure(profile,raw_id)
	if int(data.get("reference_profile_version",0))>=version:
		return false
	var role := str(reference.get("role","RIFLER"))
	if not role in ROLES:
		return false
	var base := clampf(float(reference.get("base",overall(data))),1.0,99.0)
	var potential := clampf(float(reference.get("potential",data.get("potential",base))),base,99.0)
	var kind := str(data.get("talent_class",talent_class(id)))
	var max_attribute := float(NPC_LIMITS.get(kind,89.0))
	var role_biases := {"RIFLER":[7,0,7,0,7,-2,-1,-5,-5,2],"ENTRY":[6,7,3,7,2,-3,-5,-4,-5,-3],"AWP":[5,8,-9,0,6,3,5,-4,-4,4],"SUPPORT":[-3,-4,-3,-2,-2,4,5,8,7,1],"IGL":[-6,-6,-5,-4,-2,9,6,6,10,2]}
	var role_bias: Array = role_biases.get(role,[0,0,0,0,0,0,0,0,0,0])
	var specialty_order: Array = range(10)
	specialty_order.sort_custom(func(x: int,y: int) -> bool: return float(role_bias[x])<float(role_bias[y]) if role_bias[x]!=role_bias[y] else x<y)
	var rng := RandomNumberGenerator.new()
	rng.seed = (id+"/reference-profile-"+str(version)).hash()
	var attributes: Dictionary = data["attributes"]
	var caps: Dictionary = data.get("attribute_caps",{})
	data["potential"] = maxf(float(data.get("potential",potential)),potential)
	var keys: Array = MECHANICS+MENTAL
	for i in range(keys.size()):
		var key: String = keys[i]
		var offset: float = SPECIALTY_OFFSETS[specialty_order.find(i)]
		var cap := minf(max_attribute,float(data["potential"])+offset)
		var target := clampf(base+float(role_bias[i])+rng.randf_range(-2.0,2.0),1.0,94.0)
		var current_value := float(attributes.get(key,base))
		var next_value := maxf(current_value,minf(cap,target))
		attributes[key] = maxf(current_value,Age._bounded(next_value))
		caps[key] = maxf(float(caps.get(key,1.0)),maxf(cap,float(attributes[key])))
	data["attributes"] = attributes
	data["attribute_caps"] = caps
	var maps: Dictionary = data["maps"]
	for map_name in MAPS:
		var target_map := clampf(base+rng.randf_range(-6.0,6.0),1.0,100.0)
		maps[map_name] = maxf(float(maps.get(map_name,base)),minf(map_limit(data),target_map))
	data["maps"] = maps
	data["consistency"] = maxf(float(data.get("consistency",60.0)),float(reference.get("consistency_floor",76.0)))
	data["reference_profile_version"] = version
	data["reference_role_known"] = bool(reference.get("role_known",false))
	data["real_profile_v1"] = true
	profile["skill"] = overall(data)
	data["peak_ovr"] = maxf(float(data.get("peak_ovr",profile["skill"])),float(profile["skill"]))
	return true

static func _improve(data: Dictionary, keys: Array, amount: float) -> void:
	var a: Dictionary = data["attributes"]
	var potential := Age.age_ceiling(data)
	var budget := AgeModel.growth_budget(data,MECHANICS+MENTAL)
	for key in keys:
		var old := float(a[key])
		# Individual ceilings may sit above overall potential, but age still matters.
		var ceiling := maxf(1.0,attribute_limit(data,str(key)) - maxf(0.0,float(data["potential"])-potential))
		var gain := amount * clampf((100.0 - old) / 65.0, 0.2, 1.0)
		gain *= clampf((ceiling-old)/18.0,0.0,1.0)
		var next := _bounded_growth(old,old+gain,ceiling)
		if next-old>budget: next=old+floorf(budget*1000.0)/1000.0
		a[key]=next
		budget=maxf(0.0,budget-maxf(0.0,next-old))
	Age._record_peak(data)

static func _note_training(data: Dictionary, units: float) -> void:
	data["training_sessions"] = int(data["training_sessions"]) + 1
	data["training_units"] = float(data["training_units"]) + units

static func train_role(profile: Dictionary, role: String, intensity: float = 1.0) -> void:
	if not ROLE_KEYS.has(role):
		return
	var data := Age.ensure(profile)
	Growth._player_growth(profile, data, "ROLE", ROLE_KEYS[role], 0.0, intensity)
	profile["skill"] = overall(data)

# Autonomous practice is a 30-minute role drill, not a second growth formula.
# A 90-minute manual drill earns the same credit per minute.
# Same growth source and same 30-minute unit as individual role practice.
# Demo and opponent analysis focus on mental/tactical attributes instead of aim.
static func train_team_focus(profile: Dictionary,role: String,focus: String,day: int,efficiency: float=1.0) -> float:
	var factor:=preload("res://scripts/match_controller_rules.gd").training_factor(profile)
	if not focus in ["DEMO","OPPONENT","TACTICS"]: return train_npc(profile,role,factor,day,efficiency)
	var data:=Age.ensure(profile)
	var credit:=Growth._player_growth(profile,data,"ROLE",MENTAL,0.0,factor,day,efficiency/3.0)
	if credit>0.0 and data.has("prospect_rust"): _recover_prospect_rust(profile,data,Growth.practice_quality(profile))
	profile["skill"]=overall(data)
	return credit

static func train_npc(profile: Dictionary, role: String, intensity: float, activity_day: int = -2147483648, efficiency: float = 1.0) -> float:
	var data := Age.ensure(profile)
	var credit := Growth._player_growth(profile,data,"ROLE",ROLE_KEYS.get(role,MENTAL),0.0,intensity,activity_day,efficiency/3.0)
	if credit>0.0 and data.has("prospect_rust"):
		_recover_prospect_rust(profile,data,Growth.practice_quality(profile))
	profile["skill"] = overall(data)
	return credit

static func practice_aim(profile: Dictionary, mode: String, activity_day: int = -2147483648) -> void:
	# Age.ensure still creates or migrates legacy diaries before the ledger.
	# For a current diary, publish the final sample even at zero credit.
	var data := Age.ensure(profile,"",true,true)
	var keys: Array = {"RIFLE": ["aim", "spray", "crosshair"], "PISTOL": ["aim", "movement", "reaction"], "AWP": ["aim", "reaction", "crosshair"]}.get(mode, ["aim"])
	var day := int(data["age_day"]) if activity_day == -2147483648 else activity_day
	Growth._player_growth(profile, data, "AIM_DUEL", keys, 0.0,1.0,day,1.0,true)
	Age.record_history(profile)
	if not bool(data["is_player"]):
		AdaptiveTraining.practice(profile,day,15)
	profile["skill"] = overall(data)

# Both manual DM steps and autonomous DM segments settle the same three-minute unit.
# The NPC caller reuses the already validated development dictionary for a batch.
static func practice_dm_credit(profile: Dictionary,data: Dictionary,keys: Array,quality: float,activity_day: int,unit_scale: float = 1.0) -> void:
	Growth._player_growth(profile,data,"DEATHMATCH",keys,0.0,quality,activity_day,unit_scale)

# The caller commits history before leaving the synchronous DM window.
# Never defer the training ledger, fatigue-dependent learning or peak checks.
static func practice_dm_credit_deferred(profile: Dictionary,data: Dictionary,keys: Array,quality: float,activity_day: int,unit_scale: float,ledger: Variant=null) -> bool:
	# A synchronous NPC slice validates its ledger once. Between steps only
	# the DM count changes type. Preserve progress_state's int→float conversion
	# even when the daily budget is exhausted on the next step.
	if ledger!=null and ledger["counts"].has("DEATHMATCH"):
		ledger["counts"]["DEATHMATCH"]=float(ledger["counts"]["DEATHMATCH"])
	return Growth._player_growth(profile,data,"DEATHMATCH",keys,0.0,quality,activity_day,unit_scale,true,ledger)>0.0

static func practice_dm(profile: Dictionary, keys: Array, quality: float) -> Dictionary:
	var data := Age.ensure(profile)
	practice_dm_credit(profile,data,keys,quality,int(data["age_day"]))
	return data["practice_v2"]["last"].get("attributes",{}).duplicate(true)

static func _bounded(value: float) -> float:
	return Age._bounded(value)

static func peak_capacity(data: Dictionary) -> float:
	return Age.peak_capacity(data)

static func _can_skip_age_numeric(profile: Dictionary, data: Dictionary, day: int) -> bool:
	return Age._can_skip_age_numeric(profile, data, day)

static func ensure(profile: Dictionary, identity: String = "", refresh_age: bool = true, defer_sample: bool = false, daily_age_day: int = 0) -> Dictionary:
	return Age.ensure(profile, identity, refresh_age, defer_sample, daily_age_day)

static func age_date(day: int) -> AgeDate:
	return Age.age_date(day)

static func age_on_day(data: Dictionary, day: int, today_hint: AgeDate=null) -> int:
	return Age.age_on_day(data, day, today_hint)

static func is_birthday(data: Dictionary, day: int) -> bool:
	return Age.is_birthday(data, day)

static func apply_initial_player_birth(profile: Dictionary, birth_day: int, start_day: int) -> bool:
	return Age.apply_initial_player_birth(profile, birth_day, start_day)

static func _refresh_age(data: Dictionary, day: int, decay: bool = true, force: bool = false, today_hint: AgeDate=null) -> float:
	return Age._refresh_age(data, day, decay, force, today_hint)

static func sync_age(profile: Dictionary, day: int, decay: bool = true, today_hint: AgeDate=null) -> Dictionary:
	return Age.sync_age(profile, day, decay, today_hint)

static func training_pace(data: Dictionary) -> float:
	return Age.training_pace(data)

static func history_snapshot(data: Dictionary, day: int) -> Dictionary:
	return Age.history_snapshot(data, day)

static func record_history(profile: Dictionary, day: int = -1) -> void:
	Age.record_history(profile, day)

static func history_at(data: Dictionary, day: int) -> Dictionary:
	return Age.history_at(data, day)

static func history_snapshot_from_entry(entry: Dictionary) -> Dictionary:
	return Age.history_snapshot_from_entry(entry)

static func age_ceiling(data: Dictionary) -> float:
	return Age.age_ceiling(data)

static func _record_peak(data: Dictionary) -> float:
	return Age._record_peak(data)

static func progress_state(data: Dictionary, activity_day: int = -2147483648) -> Dictionary:
	return Growth.progress_state(data, activity_day)

static func practice_used_on(profile: Dictionary, day: int) -> float:
	return Growth.practice_used_on(profile, day)

static func remaining_practice(profile: Dictionary) -> float:
	return Growth.remaining_practice(profile)

static func practice_quality(profile: Dictionary) -> float:
	return Growth.practice_quality(profile)

static func practice_rate(used: float) -> float:
	return Growth.practice_rate(used)

static func practice_efficiency(profile: Dictionary, used: float) -> float:
	var player := bool(profile.get("development",{}).get("is_player",profile.get("id","you")=="you"))
	if used>=Growth.practice_limit(player)-0.00001: return 0.0
	return practice_quality(profile)*Growth.practice_rate(used,player)

static func _native_growth_values(data: Dictionary, keys: Array, broad: float, cap: float, learning: float, credit: float, quality: float) -> PackedFloat64Array:
	return Growth._native_growth_values(data, keys, broad, cap, learning, credit, quality)

static func _player_growth(profile: Dictionary, data: Dictionary, source: String, keys: Array, broad: float, intensity: float = 1.0, activity_day: int = -2147483648, unit_scale: float = 1.0, defer_history: bool = false,dm_ledger: Variant=null) -> float:
	return Growth._player_growth(profile, data, source, keys, broad, intensity, activity_day, unit_scale, defer_history, dm_ledger)

static func train_npc_batch(profiles: Array,roles: Array,intensities: Array,day: int) -> PackedFloat64Array:
	return Growth.train_npc_batch(profiles, roles, intensities, day)

static func _growth_packet(jobs: Array) -> PackedFloat64Array:
	return Growth._growth_packet(jobs)

static func train(profile: Dictionary, focus: String, intensity: float = 1.0) -> bool:
	return Growth.train(profile, focus, intensity)

static func preview_training(profile: Dictionary, focus: String, intensity: float = 1.0) -> Dictionary:
	return Growth.preview_training(profile, focus, intensity)

static func practice(profile: Dictionary, map_name: String, role: String, rating: float, _npc: bool = false, source: String = "FACEIT", rounds: int = 24, activity_day: int = -2147483648) -> void:
	Growth.practice(profile, map_name, role, rating, _npc, source, rounds, activity_day)

static func _live_growth_packet(jobs: Array) -> PackedFloat64Array:
	return Growth._live_growth_packet(jobs)

static func practice_live_batch(profiles: Array,board: Array,map_name: String,rounds: int,day: int) -> bool:
	return Growth.practice_live_batch(profiles, board, map_name, rounds, day)
