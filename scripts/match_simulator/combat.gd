extends RefCounted

const CombatInputSnapshot = preload("res://scripts/match_input_snapshot.gd")
const MatchChat = preload("res://scripts/faceit_match_chat.gd")
var match_chat_state: Dictionary = {}
const CSMeta = preload("res://scripts/cs_meta.gd")
var meta_snapshot: Dictionary = {}
const Chemistry = preload("res://scripts/team_chemistry.gd")
const AntiCheat = preload("res://scripts/faceit_anticheat.gd")
const RatingModel = preload("res://scripts/match_rating.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const ScoreRules = preload("res://scripts/match_score_rules.gd")

const DynamicCareer = preload("res://scripts/dynamic_career.gd")
const ControllerRules = preload("res://scripts/match_controller_rules.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const MatchPerformanceModel = preload("res://scripts/match_performance.gd")
const RankedModel = preload("res://scripts/ranked_match_model.gd")
const RoundV4 = preload("res://scripts/faceit_round_model.gd")
const Incidents = preload("res://scripts/match_incidents.gd")
const RankedGrief=preload("res://scripts/ranked_grief.gd")
var grief_plan: Dictionary={}

const GameData = preload("res://scripts/game_data.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const RoleSystem = preload("res://scripts/role_system.gd")
const CTPositions = preload("res://scripts/ct_positions.gd")
const ROLES = RoleSystem.ROLES
const MAP_BONUS = {"MIRAGE": 2.0, "INFERNO": 1.0, "ANCIENT": 3.0, "NUKE": 4.0, "ANUBIS": -1.0}
const TACTICS = ["BALANCED", "FAST", "DEFAULT"]
const BUY_MODES = ["AUTO", "FORCE", "SAVE"]
const FULL_BUY_CASH := 3700
const MAX_REGULAR_OVERTIME_INDEX := 204
const ROUND_TIMER_START_KILLS := 6
const ROUND_TIMER_EXPIRE_CHANCE := 0.25
# Match-local K/D momentum is independent of the V7 condition-power modifier.
const ROUND_MOMENTUM_DECAY := 0.86
# Preserve v1 replay behavior; current models use the requested .48 / +/-8 curve.
const ROUND_MOMENTUM_LEGACY_PER_KD := 0.7
const ROUND_MOMENTUM_LEGACY_LIMIT := 8.0
const ROUND_MOMENTUM_PER_KD := 0.48
const ROUND_MOMENTUM_LIMIT := 8.0
const COUNTERS = ["kills", "deaths", "assists", "damage", "headshots", "multi", "kas"]
var rng := RandomNumberGenerator.new()
# A settled LIVE room keeps its order, complete typed ledger and RNG. Only
# the append-only round rows are packed. Direct engine access restores the
# original mutable API, while UI reads unpack directly into their own copy.
var _result: Dictionary = {}
var _packed_rounds := PackedByteArray()
var _uncompressed_size := 0
var settled_summary: Dictionary = {}
var result: Dictionary:
	get:
		if not _packed_rounds.is_empty():
			_result["rounds"]=_unpack_rounds()
			_packed_rounds=PackedByteArray()
			_uncompressed_size=0
			settled_summary={}
		return _result
	set(value):
		_result=value
		_packed_rounds=PackedByteArray()
		_uncompressed_size=0
		settled_summary={}
var players: Array[Dictionary] = []
var score: Array[int] = [0, 0]
var morale: Array[float] = [0.0, 0.0]
var cohesion: Array[float] = [0.0, 0.0]
var loss_streak: Array[int] = [0, 0]
var decider_team := -1
var starts_ct := false
var our_elo := 650
var enemy_elo := 650
var finished := false
# Diagnostic switch; production matches always use the exact power cache.
var power_cache_enabled := true
# Match-owned, immutable inputs only. Per-round morale, form and gear stay live.
var match_constants_enabled := true
# Independent switch for deterministic comparison with the previous engine.
var round_terms_enabled := true
# The autonomous LIVE engine owns its roster through the whole match. Leave
# general-purpose/raw engine callers on the original round-local path.
var owned_live_context := false
var fast_live_incident_ranks := false
var reuse_owned_live_factors := false
var compact_owned_live_start := false
var used_compact_live_start := false
var compact_live_role_search := false
var flat_live_rating := false
var _live_round_contributions := PackedFloat64Array()
var _live_contacts: Array[Dictionary] = []
var _live_headshots: Array[Dictionary] = []
var _live_support: Array[float] = []
var _live_captains: Array[float] = []
const NativeRound = preload("res://scripts/native_faceit_round.gd")
var native_round_enabled := NativeRound.enabled
var native_round_count := 0
# 0 CPU only, 1 shadow observation, 2 cooperative worker candidate eligible.
# Runtime scheduling metadata only; never saved or used in the combat model.
var cuda_batch_scope := 0
var _native_round: RefCounted
var _round_power_terms: Array[Dictionary] = []
const WEAPON_POWER := {"PISTOL":0.0,"SMG":9.0,"RIFLE":19.0,"AWP":23.0}
const WEAPON_KEYS := {"PISTOL":0,"SMG":1,"RIFLE":2,"AWP":3}
var _power_prefixes: Array[Dictionary] = []
var _leader_bonuses: Array[float] = []
var _ct_familiarity: Array[float] = []
# V6 reduced map-day variance. V7 calibrates condition impact and late-round crossfire.
const ROUND_BALANCE_VERSION := Form.COMBAT_BALANCE_VERSION
var round_balance_model := ROUND_BALANCE_VERSION
var rating_model_version := RatingV2.CURRENT
var overtime_rules_version := ScoreRules.CURRENT
# Side and scoreboard order remain frozen. Personal stats use identity,
# including amateur brackets where the player may be on side B.
var human_board_index := 0
var pair_scores: Array = []
var pair_opportunities: Array[int] = []
var pair_trades: Array[int] = []
var pair_assists: Array[int] = []
var chemistry_active := false
var private_ac_events: Dictionary = {}
var incident_history: Array = []
var incident_seed: int = 0
var incident_pending: Dictionary = {}
var interactive_incidents := false

const ProGame = preload("res://scripts/pro_game_skill.gd")

func pack_settled_rounds(summary: Dictionary) -> void:
	if not finished or not owned_live_context or not _packed_rounds.is_empty(): return
	var rows: Array=_result["rounds"]
	if rows.is_empty() or rows.size()>128: return
	var packed:=var_to_bytes(rows)
	if packed.is_empty(): return
	# Repeated round and event keys compress well. Keep the original typed
	# bytes unless the smaller buffer round-trips exactly before publication.
	var compressed:=packed.compress(FileAccess.COMPRESSION_FASTLZ)
	if not compressed.is_empty() and compressed.size()<packed.size() and compressed.decompress(packed.size(),FileAccess.COMPRESSION_FASTLZ)==packed:
		_uncompressed_size=packed.size()
		packed=compressed
	# Don't change an already published result or a pending UI snapshot.
	_result=_result.duplicate()
	_result["rounds"]=[]
	_packed_rounds=packed
	settled_summary=summary
	_native_round=null
	_live_contacts.clear()
	_live_headshots.clear()
	_live_support.clear()
	_live_captains.clear()
	_round_power_terms.clear()
	_power_prefixes.clear()

func _unpack_rounds() -> Array:
	if _uncompressed_size>0:
		return bytes_to_var(_packed_rounds.decompress(_uncompressed_size,FileAccess.COMPRESSION_FASTLZ))
	return bytes_to_var(_packed_rounds)

func detached_result() -> Dictionary:
	var copy:=_result.duplicate(true)
	if not _packed_rounds.is_empty():
		copy["rounds"]=_unpack_rounds()
	return copy

func _reset_economy(amount: int) -> void:
	loss_streak = [0, 0]
	for p in players:
		p["money"] = amount
		p["saved"] = false
		p["weapon"] = "PISTOL"
		p["armor"] = false
		p["utility"] = 0
		p["kit"] = false

func _spend(p: Dictionary, amount: int) -> bool:
	if int(p["money"]) < amount:
		return false
	p["money"] -= amount
	return true

# A rifle already carried over counts toward the next coordinated buy.
func _team_budget(side: int) -> Dictionary:
	var cash := 0
	var ready := 0
	var carried := 0
	for i in range(side * 5, side * 5 + 5):
		var p: Dictionary = players[i]
		var has_rifle := bool(p["saved"]) and str(p["weapon"]) in ["RIFLE", "AWP"]
		cash += int(p["money"])
		carried += int(has_rifle)
		ready += int(has_rifle or int(p["money"]) >= FULL_BUY_CASH)
	return {"cash": cash, "ready": ready, "carried": carried}

func _auto_plan(side: int, pistol: bool, known_budget: Dictionary = {}) -> String:
	if pistol:
		return "PISTOL"
	var budget := _team_budget(side) if known_budget.is_empty() else known_budget
	if int(budget["ready"]) >= 3:
		return "FULL"
	var rival := 1 - side
	if ScoreRules.match_point(score[side],score[rival],overtime_rules_version):
		return "FORCE"
	if int(budget["carried"]) >= 2 and int(budget["cash"]) >= 11000:
		return "FORCE"
	return "SAVE"

func economy_preview(side: int, requested: String = "AUTO") -> Dictionary:
	if players.size() != 10 or finished:
		return {}
	var index: int = result["rounds"].size()
	if ScoreRules.pistol(index,overtime_rules_version):
		return {"cash": 4000, "ready": 0, "carried": 0, "plan": "SAVE" if requested == "SAVE" else "PISTOL", "reset": true}
	if ScoreRules.overtime_reset(index,overtime_rules_version):
		return {"cash": 50000, "ready": 5, "carried": 0, "plan": "FULL" if requested == "AUTO" else requested, "reset": true}
	var budget := _team_budget(side)
	budget["plan"] = _auto_plan(side, false,budget) if requested == "AUTO" else requested
	budget["reset"] = false
	return budget

func _buy(i: int, mode: String, pistol: bool, ct: bool) -> Dictionary:
	var p: Dictionary = players[i]
	var before := int(p["money"])
	if not p["saved"]:
		p["weapon"] = "PISTOL"
		p["armor"] = false
		p["kit"] = false
	p["utility"] = 0
	if pistol:
		if mode != "SAVE":
			p["armor"] = _spend(p, 650)
	elif mode != "SAVE":
		var role: String = result["scoreboard"][i]["role"]
		var force := mode == "FORCE"
		# A sniper can upgrade a saved rifle on a full buy. No free AWP or
		# sale/refund: replacing the previous weapon costs the full price.
		if role == "AWP" and p["weapon"] != "AWP" and int(p["money"]) >= 5600 and _spend(p,4750):
			p["weapon"] = "AWP"
		elif p["weapon"] == "PISTOL" or p["weapon"] == "SMG":
			if int(p["money"]) >= (2700 if force else FULL_BUY_CASH) and _spend(p, 2700):
				p["weapon"] = "RIFLE"
			elif (force or int(p["money"]) >= 2400) and _spend(p, 1250):
				p["weapon"] = "SMG"
		if p["weapon"] != "PISTOL" and not p["armor"]:
			p["armor"] = _spend(p, 650)
		if p["weapon"] != "PISTOL" or force:
			var utility_target := 3 if role=="SUPPORT" else 2
			for j in range(maxi(0, utility_target - int(p["utility"]))):
				if _spend(p, 300):
					p["utility"] += 1
			if ct and not p["kit"]:
				p["kit"] = _spend(p, 400)
	return {"player": i, "weapon": p["weapon"], "armor": p["armor"], "utility": p["utility"], "kit": p["kit"], "cash_before": before, "spent": before - int(p["money"]), "cash_after_buy": p["money"]}

# Refresh on every start_match, including reuse of an engine and save replay.
func _reset_match_constants() -> void:
	if _native_round!=null: _native_round.reset()
	native_round_count=0
	_round_power_terms.clear()
	_power_prefixes.clear()
	_live_contacts.clear()
	_live_headshots.clear()
	_live_support.clear()
	_live_captains.clear()
	_leader_bonuses = [0.0,0.0]
	_ct_familiarity.clear()
	for i in range(10):
		_power_prefixes.append({})
		_round_power_terms.append({})
		var row: Dictionary = result["scoreboard"][i]
		var role := str(row["role"])
		var ct_pos := str(row.get("ct_position",""))
		_ct_familiarity.append(0.0 if ct_pos.is_empty() else (2.0 if ct_pos==RoleSystem.preferred_ct(str(result["map"]),role) else -1.0))
		if role=="IGL":
			_leader_bonuses[int(i>=5)] = float(players[i]["role_skill"])*0.03 + float(players[i]["development"]["attributes"]["game_sense"])*0.03

# Preserve the original left-to-right float arithmetic. Only the prefix is
# invariant between rounds; form, equipment utility, morale and cohesion are not.
func _power_prefix(i: int, step: int, ct: bool, weapon: String) -> float:
	var code := int(WEAPON_KEYS.get(weapon,-1))
	var key := code*4+int(ct)*2+int(step>=4)
	var cached: Dictionary = _power_prefixes[i]
	if match_constants_enabled and code>=0 and cached.has(key):
		return float(cached[key])
	var data: Dictionary = players[i]["development"]
	var a: Dictionary = data["attributes"]
	var mechanics: float = MatchPerformanceModel.mechanical(a,weapon)
	var mental: float = MatchPerformanceModel.decision(a,step,ct)
	var map_skill := float(data["maps"].get(str(result["map"]).to_upper(),34.0))
	var value := 25.0 + mechanics * (0.53/0.55) + mental + map_skill * 0.08
	if round_balance_model>=RankedModel.VERSION: value += RankedModel.execution_bonus(a,weapon)
	if match_constants_enabled and code>=0: cached[key] = value
	return value

func _power(i: int, step: int, ct: bool, tactic: String) -> float:
	var p: Dictionary = players[i]
	var side_index := 0 if i < 5 else 1
	var role: String = result["scoreboard"][i]["role"]
	var weapon_power: float = WEAPON_POWER.get(p["weapon"], 0.0)
	weapon_power += CSMeta.offset(meta_snapshot,"weapon",str(p["weapon"]))
	var data: Dictionary = p["development"]
	var a: Dictionary = data["attributes"]
	var value: float = _power_prefix(i,step,ct,str(p["weapon"])) + float(p["form"]) + float(p["match_variation"]) + float(p["condition_power"]) + weapon_power + morale[side_index] + cohesion[side_index] * 5.0
	value += MatchPerformanceModel.style_power(str(p["playing_style"]),step,str(p["weapon"]))
	value += 5.0 if p["armor"] else 0.0
	value += float(p["utility"]) * 2.0
	var mastery := float(p["role_skill"])
	value += (mastery-float(p["skill"]))*0.30
	value += (2.0 + mastery * 0.04 + (float(a["reaction"]) + float(a["movement"])) * 0.05) if role == "ENTRY" and step < 3 else 0.0
	value += (2.0 + mastery * 0.04 + (float(a["reaction"]) + float(a["positioning"])) * 0.05) if role == "AWP" and p["weapon"] == "AWP" else 0.0
	value += (mastery * 0.035 + float(a["spray"]) * 0.05) if role == "RIFLER" and p["weapon"] == "RIFLE" else 0.0
	value += (mastery * 0.02 + float(a["utility"]) * 0.05) if role == "SUPPORT" and int(p["utility"]) > 0 else 0.0
	var leader_bonus := _leader_bonuses[side_index] if match_constants_enabled else 0.0
	if not match_constants_enabled:
		for member in range(side_index*5,side_index*5+5):
			if result["scoreboard"][member]["role"]=="IGL":
				leader_bonus = float(players[member]["role_skill"])*0.03 + float(players[member]["development"]["attributes"]["game_sense"])*0.03
	value += leader_bonus
	var ct_pos := str(result["scoreboard"][i].get("ct_position",""))
	if ct and not ct_pos.is_empty():
		# Keep a modest familiarity bonus; weapon and round phase decide the
		# situational advantage. T-side roles keep their existing mechanics.
		value += _ct_familiarity[i] if match_constants_enabled else (2.0 if ct_pos == RoleSystem.preferred_ct(str(result["map"]),role) else -1.0)
		value += CTPositions.power(str(p["ct_type"]),step,str(p["weapon"]),true)
	value += float(MAP_BONUS.get(str(result["map"]).to_upper(), 0.0)) if ct else 0.0
	if int(meta_snapshot.get("serial",0))>0:
		if ct: value += CSMeta.offset(meta_snapshot,"map_ct",str(result["map"]).to_upper())
		if tactic=="BALANCED" or (tactic=="FAST" and step<3) or (tactic=="DEFAULT" and step>=3):
			value += CSMeta.offset(meta_snapshot,"tactic",tactic)
	if tactic == "FAST":
		value += 5.0 if step < 3 else -4.0
	elif tactic == "DEFAULT":
		value += -2.0 if step < 3 else 4.0
	# Professional opposition punishes a lack of stage adaptation. Mechanical
	# superiority can compensate; FACEIT and amateur matches retain factor 1.
	if round_balance_model>=RoundV4.VERSION: value+=RoundV4.awp_bonus(a,str(p["weapon"]),step,ct)
	return maxf(8.0, value*float(p.get("pro_game_factor",1.0))+AntiCheat.combat_bonus(str(p.get("ac_mode","")),step,ct,str(p["weapon"]),int(p.get("ac_effects_version",1))))

# Cache only match-owned immutable inputs. Preserve the original sequence of
# floating point additions; equipment, utility, form, morale and cohesion
# continue to be read from the live round for every power evaluation.
# Store the 19 coefficients as doubles directly, including on the scripted
# fallback. The native round packet consumes this exact same layout.
func _round_terms(i: int, step: int, ct: bool, weapon: String, phase: int) -> PackedFloat64Array:
	var code := int(WEAPON_KEYS.get(weapon,-1))
	var key := code*6+phase*2+int(ct)
	var cache: Dictionary = _round_power_terms[i]
	if code>=0 and cache.has(key): return cache[key]
	var p: Dictionary = players[i]
	var row: Dictionary = result["scoreboard"][i]
	var role: String = row["role"]
	var data: Dictionary = p["development"]
	var a: Dictionary = data["attributes"]
	var mastery := float(p["role_skill"])
	var map_name := str(result["map"]).to_upper()
	var ct_pos := str(row.get("ct_position",""))
	var weapon_power: float = WEAPON_POWER.get(weapon,0.0)
	weapon_power += CSMeta.offset(meta_snapshot,"weapon",weapon)
	var terms:=PackedFloat64Array([
		_power_prefix(i,step,ct,weapon), weapon_power,
		MatchPerformanceModel.style_power(str(p["playing_style"]),step,weapon),
		(mastery-float(p["skill"]))*0.30,
		(2.0+mastery*0.04+(float(a["reaction"])+float(a["movement"]))*0.05) if role=="ENTRY" and step<3 else 0.0,
		(2.0+mastery*0.04+(float(a["reaction"])+float(a["positioning"]))*0.05) if role=="AWP" and weapon=="AWP" else 0.0,
		(mastery*0.035+float(a["spray"])*0.05) if role=="RIFLER" and weapon=="RIFLE" else 0.0,
		(mastery*0.02+float(a["utility"])*0.05) if role=="SUPPORT" else 0.0,
		_leader_bonuses[int(i>=5)],
		_ct_familiarity[i] if ct and not ct_pos.is_empty() else 0.0,
		CTPositions.power(str(p["ct_type"]),step,weapon,true) if ct and not ct_pos.is_empty() else 0.0,
		float(MAP_BONUS.get(map_name,0.0)) if ct else 0.0,
		CSMeta.offset(meta_snapshot,"map_ct",map_name) if ct else 0.0,
		CSMeta.offset(meta_snapshot,"tactic","BALANCED"),
		CSMeta.offset(meta_snapshot,"tactic","FAST"),
		CSMeta.offset(meta_snapshot,"tactic","DEFAULT"),
		float(p.get("pro_game_factor",1.0)), AntiCheat.combat_bonus(str(p.get("ac_mode","")),step,ct,weapon,int(p.get("ac_effects_version",1))),
		RoundV4.awp_bonus(a,weapon,step,ct) if round_balance_model>=RoundV4.VERSION else 0.0
	])
	if code>=0: cache[key] = terms
	return terms

func _round_power(i: int, step: int, ct: bool, tactic: String) -> float:
	if not match_constants_enabled or not round_terms_enabled:
		return _power(i,step,ct,tactic)
	var p: Dictionary = players[i]
	var phase := 0 if step<3 else (1 if step<4 else 2)
	var t := _round_terms(i,step,ct,str(p["weapon"]),phase)
	var side_index := int(i>=5)
	var value: float = t[0] + float(p["form"]) + float(p["match_variation"]) + float(p["condition_power"]) + t[1] + morale[side_index] + cohesion[side_index]*5.0
	value += t[2]
	value += 5.0 if p["armor"] else 0.0
	var utility := int(p["utility"])
	value += float(p["utility"])*2.0
	value += t[3]
	value += t[4]
	value += t[5]
	value += t[6]
	value += t[7] if utility>0 else 0.0
	value += t[8]
	if ct:
		value += t[9]
		value += t[10]
	value += t[11]
	if int(meta_snapshot.get("serial",0))>0:
		if ct: value += t[12]
		if tactic=="BALANCED": value += t[13]
		elif tactic=="FAST" and step<3: value += t[14]
		elif tactic=="DEFAULT" and step>=3: value += t[15]
	if tactic=="FAST":
		value += 5.0 if step<3 else -4.0
	elif tactic=="DEFAULT":
		value += -2.0 if step<3 else 4.0
	if round_balance_model>=RoundV4.VERSION: value+=t[18]
	return maxf(8.0,value*t[16]+t[17])

# Only utility and the phase can change the base power inside a round.
# Reapply the clutch bonus separately after each elimination.
func _duelist_power(i: int, step: int, phase: int, ct: bool, tactic: String, alone: bool, keys: Array[int], values: Array[float]) -> float:
	var key:=phase*8+int(players[i]["utility"])
	if not power_cache_enabled or keys[i]!=key:
		keys[i]=key
		values[i]=_round_power(i,step,ct,tactic)
	var power:=values[i]
	if alone: power+=float(players[i]["development"]["attributes"]["clutch"])*0.12
	return power

# Keep gear, aim, utility, team numbers and roles relevant, while reducing
# the double amplification of a single opening kill and round momentum.
# This changes actual duel probabilities, never the final score.
func _duel_chance(first: float,second: float,numbers: float) -> float:
	if round_balance_model==1:
		return MatchPerformanceModel.duel_chance(first,second,numbers)
	# The alive-count delta already captures the opening pick. Applying a
	# second bonus once the advantage reaches 2+ players made early rounds
	# snowball too hard and suppressed the losing side's chance to recover.
	var duel_edge := (first-second)/39.0+numbers*0.065
	return clampf(1.0/(1.0+exp(-clampf(duel_edge,-8.0,8.0))),0.04,0.96)

# Native and scripted rounds consume exactly the same probability and
# contact modifiers, without adding RNG draws or altering clean players.
func _cheat_headshot(i: int, weapon: String, condition: float) -> float:
	var p: Dictionary = players[i]
	var base := MatchPerformanceModel.headshot_chance(p["development"]["attributes"],weapon,condition)
	return AntiCheat.headshot_probability(base,str(p.get("ac_mode","")),weapon,int(p.get("ac_effects_version",1)))

func _cheat_contact(i: int, step: int, ct: bool) -> float:
	var p: Dictionary = players[i]
	return AntiCheat.contact_multiplier(str(p.get("ac_mode","")),step,ct,int(p.get("ac_effects_version",1)))

# Preserve the original order of multiplications. Step dependencies in each
# factor are limited to the opening/middle/late position buckets. Condition,
# fatigue, spent utility and pair relationships are not contact inputs.
func _round_contact(i: int, step: int, ct: bool, tactic: String, weapon: String) -> float:
	var p: Dictionary=players[i]
	var contact:=MatchPerformanceModel.contact_weight(str(result["scoreboard"][i]["role"]),step,ct,tactic) * MatchPerformanceModel.match_contact_multiplier(float(p["match_variation"])) * MatchPerformanceModel.style_contacts(str(p["playing_style"]),step,weapon) * CTPositions.contact(str(p["ct_type"]),step,ct)
	if round_balance_model>=RankedModel.VERSION: contact*=RankedModel.initiative(p["development"]["attributes"],weapon)
	return contact*_cheat_contact(i,step,ct)

func _owned_live_contact(i: int, step: int, ct: bool, tactic: String, phase: int)->float:
	var weapon:=str(players[i]["weapon"])
	var code:=int(WEAPON_KEYS.get(weapon,-1))
	# FAST is the only distinct contact tactic; other supported tactics
	# differ only in power, plant, and economy, which still run as usual.
	if code<0: return _round_contact(i,step,ct,tactic,weapon)
	var key:=code*12+phase*4+int(ct)*2+int(tactic=="FAST")
	var row: Dictionary=_live_contacts[i]
	if not row.has(key): row[key]=_round_contact(i,step,ct,tactic,weapon)
	return float(row[key])

func _owned_live_headshot(i: int, weapon: String, condition: float)->float:
	var row: Dictionary=_live_headshots[i]
	# An incident can change this condition mid-match. Never reuse a
	# previous round's headshot probability when its input changed.
	if row.get("condition",INF)!=condition:
		row.clear()
		row["condition"]=condition
	if not row.has(weapon): row[weapon]=_cheat_headshot(i,weapon,condition)
	return float(row[weapon])

func _use_owned_live_factors() -> bool:
	return reuse_owned_live_factors and match_constants_enabled and round_terms_enabled and power_cache_enabled

func _pick(alive: Array, powers: Array[float]) -> int:
	var total := 0.0
	for index in alive:
		total += powers[int(index)]
	var roll := rng.randf() * total
	for index in alive:
		roll -= powers[int(index)]
		if roll <= 0.0:
			return int(index)
	return int(alive.back())

func _pair_index(a: int,b: int) -> int:
	return mini(a,b)*10+maxi(a,b)

func _pair_factor(a: int,b: int) -> float:
	return Chemistry.factor(float(pair_scores[a*10+b])) if chemistry_active and a>=0 and b>=0 else 1.0

func _trade_factor(victim: int,mates: Array) -> float:
	if victim<0 or mates.is_empty() or not chemistry_active: return 1.0
	var sum := 0.0
	for mate in mates: sum+=_pair_factor(victim,int(mate))
	return sum/float(mates.size())

func _trade_pick(mates: Array,contacts: Array[float],victim: int,scratch: Array[float] = []) -> int:
	if not chemistry_active: return _pick(mates,contacts)
	# The combat loop owns this scratch buffer for the entire round. _pick
	# reads only live teammate indices; all of those are overwritten here.
	# Callers without a correctly sized buffer keep the original owned copy.
	var weights: Array[float]=scratch if scratch.size()==contacts.size() and not is_same(scratch,contacts) else contacts.duplicate()
	if not is_same(weights,scratch):
		for mate in mates: weights[int(mate)] *= _pair_factor(victim,int(mate))
	else:
		for mate in mates: weights[int(mate)] = contacts[int(mate)]*_pair_factor(victim,int(mate))
	return _pick(mates,weights)

func _name(i: int) -> String:
	return str(result["scoreboard"][i]["name"])

# These two frequent events have fixed ordered fields. Both combat paths
# can emit them directly without allocating and merging an extra dictionary.
func _kill_event(events: Array, killer: int, victim: int, weapon: String, damage: int, hs: bool, trade: bool) -> void:
	var message:="%s > %s · %s%s%s"%[_name(killer),_name(victim),weapon," · HS" if hs else ""," · TRADE" if trade else ""]
	events.append({"type":"kill","actor":killer,"target":victim,"text":message,"damage":damage,"headshot":hs,"trade":trade,"weapon":weapon})

func _assist_event(events: Array, helper: int, victim: int, utility: bool, flash: bool, damage: int) -> void:
	var kind:="flash" if flash else ("grenade" if utility else "assist")
	var message:="%s · %s on %s"%[_name(helper),"flash support" if flash else ("utility pressure" if utility else "damage assist"),_name(victim)]
	events.append({"type":kind,"actor":helper,"target":victim,"text":message,"damage":damage})

func _event(events: Array, kind: String, actor: int, target: int, message: String, extra: Dictionary = {}) -> void:
	var e := {"type": kind, "actor": actor, "target": target, "text": message}
	if not extra.is_empty(): e.merge(extra)
	events.append(e)

func send_match_chat(text: String,channel: String,reply_to: int=0) -> bool:
	if finished or result.is_empty(): return false
	return MatchChat.player_message(match_chat_state,result,text,channel,reply_to)
