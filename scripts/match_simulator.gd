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
var result: Dictionary = {}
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

# The synchronous career path and the live room both drive this same state machine.
func simulate_match(career: Dictionary, map_name: String, seed: int = -1, lobby: Dictionary = {}) -> Dictionary:
	start_match(career, map_name, seed, lobby)
	while not finished:
		play_round()
	return result

const ProGame = preload("res://scripts/pro_game_skill.gd")

func start_match(career: Dictionary, map_name: String, seed: int = -1, lobby: Dictionary = {}) -> Dictionary:
	return _start_match(career,map_name,seed,lobby,false)

# Only a detached, single-use worker input may use this constructor. Ownership
# of the lobby transfers to the engine; never pass a saved room or UI data.
func start_owned_match(career: Dictionary,map_name: String,seed: int,lobby: Dictionary) -> Dictionary:
	return _start_match(career,map_name,seed,lobby,true)

func _start_match(career: Dictionary,map_name: String,seed: int,lobby: Dictionary,owns_lobby: bool) -> Dictionary:
	if seed >= 0:
		rng.seed = seed
	else:
		rng.randomize()
	incident_seed = int(rng.seed)
	incident_history = []
	incident_pending = {}
	grief_plan={}
	interactive_incidents = false
	if not owns_lobby: lobby=lobby.duplicate(true)
	# Roll from the immutable lobby before attribute/role migration touches it.
	grief_plan=RankedGrief.plan(lobby.get("ours",[])+lobby.get("theirs",[]),lobby,int(lobby.get("grief_day",career.get("day",1))),incident_seed)
	# Older frozen LIVE/replay rooms retain their original warm-up policy.
	var warmup_policy := int(lobby.get("warmup_policy",1 if lobby.has("round_balance_model") else RoundV4.WARMUP_POLICY))
	if not lobby.is_empty(): lobby["warmup_policy"]=warmup_policy
	round_balance_model = clampi(int(lobby.get("round_balance_model",ROUND_BALANCE_VERSION)),1,ROUND_BALANCE_VERSION)
	if not lobby.is_empty(): lobby["round_balance_model"]=round_balance_model
	rating_model_version = clampi(int(lobby.get("rating_model_version",RatingV2.CURRENT)),RatingV2.LEGACY,RatingV2.CURRENT)
	overtime_rules_version = clampi(int(lobby.get("overtime_rules_version",ScoreRules.CURRENT)),ScoreRules.LEGACY,ScoreRules.CURRENT)
	meta_snapshot = CSMeta.resolve(lobby,int(career.get("day",1)))
	if not lobby.is_empty() and int(meta_snapshot["serial"])>0:
		lobby["cs_meta"]=meta_snapshot.duplicate(true)
	var pair_snapshot := Chemistry.snapshot(career,lobby)
	pair_scores = pair_snapshot.get("scores",[])
	chemistry_active=pair_scores.any(func(v): return not is_equal_approx(float(v),50.0))
	for counter in [pair_opportunities,pair_trades,pair_assists]:
		counter.resize(100)
		counter.fill(0)
	# A validated private modern NPC lobby has no controller or fallback
	# fighters. Keep its explicit per-seat form, age, tilt, motivation and
	# warmup; skip building a human career profile that nobody reads.
	var compact_start:=owned_live_context and compact_owned_live_start and round_balance_model>=ControllerRules.VERSION and not lobby.has("role_plan_ours")
	used_compact_live_start=compact_start
	var career_motivation: float = DynamicCareer.modifier(career) if not compact_start else 0.0
	var warmup_bonus := RoundV4.warmup_bonus(Form.ensure(career),Form.dm_clock(career),warmup_policy) if not compact_start else 0.0
	var match_stamp := int(lobby.get("match_start",-1))
	if round_balance_model>=RoundV4.VERSION and match_stamp<0 and (lobby.is_empty() or (lobby.get("ours",[])+lobby.get("theirs",[])).any(func(p): return str(p.get("id",""))=="you")):
		match_stamp=Form.dm_clock(career)
		if not lobby.is_empty(): lobby["match_start"]=match_stamp
	var controller_input: Dictionary = {} if compact_start else {"dynamic_career":career.get("dynamic_career",{}),"ranked_psychology":career.get("ranked_psychology",{}),"matches":career.get("matches",0)}
	var has_career_input := career.has("development") or career.has("condition") or career.has("skill")
	# Freeze the match inputs, not the entire career world.
	if not compact_start:
		career = {"player_name":career.get("player_name","ROOKIE"),"elo":career.get("elo",650),"skill":career.get("skill",34.0),"day":career.get("day",1),"development":CombatInputSnapshot.field("development",career.get("development",{})),"condition":CombatInputSnapshot.field("condition",career.get("condition",{})),"preferred_role":career.get("preferred_role","ENTRY"),"role_skills":career.get("role_skills",{}).duplicate(true),"role_matches":career.get("role_matches",{}).duplicate(true)}
	var pro_tier := str(lobby.get("pro_tier",""))
	var pro_trial := bool(lobby.get("pro_trial",false))
	score = [0, 0]
	morale = [0.0, 0.0]
	loss_streak = [0, 0]
	cohesion = [0.0, 0.0]
	finished = false
	decider_team = -1
	players = []
	private_ac_events = {}
	our_elo = int(career.get("elo", 650))
	enemy_elo = clampi(our_elo + rng.randi_range(-90, 90), 450, 2800)
	var profiles: Array = []
	if not lobby.is_empty():
		our_elo = roundi(float(lobby["our_avg"]))
		enemy_elo = roundi(float(lobby["enemy_avg"]))
		if not lobby.has("role_plan_ours"):
			for p in lobby["ours"]:
				if p["id"] == "you" and (round_balance_model<ControllerRules.VERSION or has_career_input):
					p.merge(RoleSystem.player_data(career), true)
			var requested := str(career.get("preferred_role","ENTRY")) if round_balance_model<ControllerRules.VERSION or has_career_input else ""
			RoleSystem.prepare(lobby,requested,false,"",map_name,{},owned_live_context and compact_live_role_search)
		profiles = lobby["ours"] + lobby["theirs"]
	var tier := GameData.tier_for_elo(enemy_elo)
	var opponent := _opponent_name(tier)
	if profiles.size() == 10:
		opponent = "team_" + str(profiles[5]["name"])
	var names: Array = [str(career.get("player_name", "ROOKIE")), "f0x", "mellow", "rune", "vex", "enemy-1", "enemy-2", "enemy-3", "enemy-4", "enemy-5"]
	# Complete named lobbies do not need the fallback roster lookup.
	if profiles.size()!=10 or profiles.any(func(p): return not p.has("name")):
		for level in GameData.scene_rosters():
			for team in level["teams"]:
				if team["name"] == opponent:
					for j in range(5):
						names[5 + j] = team["players"][j]
	var player_development: Dictionary={}
	var fallback_roles: Array=ROLES
	var personal_roles: Dictionary={}
	var preferred: String="ENTRY"
	if not compact_start:
		player_development=Attributes.ensure(career, "you")
		fallback_roles=ROLES.duplicate()
		personal_roles=RoleSystem.player_data(career)
		preferred=personal_roles["preferred_role"]
		var preferred_index:=fallback_roles.find(preferred)
		if preferred_index>0:
			fallback_roles[preferred_index]=fallback_roles[0]
			fallback_roles[0]=preferred
	var board: Array[Dictionary] = []
	var sim_day := int(lobby.get("simulation_day",career.get("day",1)))
	human_board_index=0
	for i in range(10):
		var profile: Dictionary = profiles[i] if profiles.size() == 10 else {}
		var team_index := 0 if i < 5 else 1
		var elo := int(profile.get("elo", our_elo if team_index == 0 else enemy_elo))
		var skill := float(profile.get("skill", clampf(30.0 + float(elo - 650) * 0.035, 18.0, 95.0)))
		var human: bool = str(profile.get("id",""))=="you" if profiles.size()==10 else i==0
		if human: human_board_index=i
		var current_human := human and (round_balance_model<ControllerRules.VERSION or has_career_input or profiles.size()!=10)
		if current_human:
			skill = float(career.get("skill", skill))
		var fallback_role: String = fallback_roles[i] if i<5 else ROLES[i%5]
		var role := str(profile.get("role", fallback_role))
		if not ROLES.has(role):
			role = ROLES[i % 5]
		var mastery := float(profile.get("role_skill",RoleSystem.skill(personal_roles,role) if current_human else skill))
		var attribute_profile: Dictionary = profile if not profile.is_empty() else {"id": "local_%d" % i, "skill": skill}
		var development: Dictionary = player_development if current_human else Attributes.ensure(attribute_profile)
		skill = Attributes.overall(development)
		var condition: Dictionary = Form.ensure(career,"you") if current_human else Form.ensure(attribute_profile)
		var participant_warmup := warmup_bonus if human else 0.0
		if round_balance_model>=RoundV4.VERSION: participant_warmup=RoundV4.warmup_bonus(condition,match_stamp,warmup_policy)
		var condition_power: float
		var effective_ovr: float
		var tilt: float
		if compact_start:
			# Both ensure() calls above normalized the exact same profile
			# fields the controller adapter would have copied back into it.
			var modifier:=Form.combat_modifier(condition,round_balance_model)
			condition_power=modifier+ControllerRules.motivation_modifier(profile)+participant_warmup
			effective_ovr=clampf(skill+modifier,1.0,100.0)
			tilt=0.0 if not pro_tier.is_empty() else Form.tilt_strength(profile,sim_day,true)
		else:
			condition_power=Form.combat_modifier(condition,round_balance_model) + (career_motivation+warmup_bonus if human else 0.0)
			if round_balance_model>=RoundV4.VERSION: condition_power=Form.combat_modifier(condition,round_balance_model)+(career_motivation if human else 0.0)+participant_warmup
			tilt=0.0 if human or not pro_tier.is_empty() else Form.tilt_strength(profile,sim_day)
			if round_balance_model>=ControllerRules.VERSION:
				var participant := profile.duplicate()
				if current_human: participant.merge(controller_input,true)
				participant["development"]=development
				participant["condition"]=condition
				participant["id"]=profile.get("id","you" if human else "local_%d"%i)
				condition_power=Form.combat_modifier(condition,round_balance_model)+ControllerRules.motivation_modifier(participant)+participant_warmup
				tilt=0.0 if not pro_tier.is_empty() else Form.tilt_strength(participant,sim_day,true)
			effective_ovr=Form.effective_ovr(skill,condition,round_balance_model)
		if tilt>0.0:
			development=development.duplicate(true)
			var temporary: Dictionary = development["attributes"]
			for key in ["game_sense","positioning"]:
				temporary[key]=float(temporary.get(key,34.0))*(1.0-lerpf(0.04,0.10,tilt))
			temporary["communication"]=float(temporary.get("communication",34.0))*(1.0-lerpf(0.05,0.15,tilt))
			temporary["aim"]=float(temporary.get("aim",34.0))*(1.0-0.04*tilt)
			condition_power-=lerpf(0.05,0.12,tilt)*skill
		var preferred_style_role := str(profile.get("preferred_role",preferred if human else role))
		var style := RankedModel.style(development,preferred_style_role) if round_balance_model>=RankedModel.VERSION else MatchPerformanceModel.playing_style(development,preferred_style_role)
		var match_variation := MatchPerformanceModel.map_variation(rng,float(development["consistency"]),style,round_balance_model)
		var row := {"dm_warmup":participant_warmup,"playing_style":style,"match_variation":match_variation,"potential_smurf": bool(profile.get("potential_smurf", false)), "potential_account_buyer": bool(profile.get("potential_account_buyer", false)), "form": float(condition["form"]), "fatigue": float(condition["fatigue"]), "confidence": float(condition["confidence"]), "effective_ovr": effective_ovr, "role_skill": mastery, "ovr": skill, "ct_position": profile.get("ct_position",""), "id": profile.get("id", "you" if i == 0 else "local_%d" % i), "name": profile.get("name", names[i]), "team": team_index, "role": role, "rounds": 0, "rating": 0.0}
		row["tilt_strength"]=tilt
		row["opening_win"]=0
		row["opening_loss"]=0
		# Snapshot public account Elo at match start, not team-average fallback.
		if profile.has("elo"): row["elo_before"]=elo
		elif human and career.has("elo"): row["elo_before"]=int(career["elo"])
		var pro_factor := 1.0
		if ProGame.TARGETS.has(pro_tier):
			var pro_level := ProGame.level(development)
			pro_factor=ProGame.multiplier(pro_level,pro_tier,pro_trial and (round_balance_model>=5 or human))
			row["pro_game_level"]=pro_level
			row["pro_game_factor"]=pro_factor
		for key in COUNTERS:
			row[key] = 0
		if rating_model_version==RatingV2.CURRENT:
			row.merge(RatingV2.blank())
			row["rating_model_version"]=rating_model_version
		board.append(row)
		var ac_mode := "" if human else AntiCheat.mode(profile)
		# Official maps are rarely compromised even by habitual FACEIT offenders.
		if not pro_tier.is_empty() and absi(("%s/%d/pro-ac" % [profile.get("id",""),seed]).hash())%1000!=0: ac_mode=""
		players.append({"grief_protected":RankedGrief.protected_player(profile) or not pro_tier.is_empty(),"ac_mode":ac_mode,"ac_effects_version":int(profile.get("_ac_model",1)),"pro_game_factor":pro_factor,"ct_type":CTPositions.kind(map_name,str(row["ct_position"])),"playing_style":style,"condition_power": condition_power, "role_skill": mastery, "development": development, "skill": clampf(skill, 0.0, 100.0), "elo": elo, "combat_elo": mini(elo, roundi(400.0 + skill * 24.0)) if bool(profile.get("account_buyer", false)) else elo, "match_variation": match_variation, "form": 0.0, "money": 800, "weapon": "PISTOL", "armor": false, "utility": 0, "kit": false, "saved": false})
	for team_index in range(2):
		var mean := float(our_elo if team_index == 0 else enemy_elo)
		var spread := 0.0
		for i in range(team_index * 5, team_index * 5 + 5):
			spread += absf(float(players[i]["elo"]) - mean) / 5.0
		var comm := 0.0
		for i in range(team_index * 5, team_index * 5 + 5):
			comm += float(players[i]["development"]["attributes"]["communication"]) / 5.0
		cohesion[team_index] = RoundV4.cohesion(comm,Chemistry.team_mean(pair_scores,team_index)) if round_balance_model>=RoundV4.VERSION else clampf(0.5 + comm / 200.0 - spread / 650.0 + (Chemistry.team_mean(pair_scores,team_index)-50.0)*0.0025, 0.2, 0.9)
	if profiles.size()==10 and round_balance_model>=ControllerRules.VERSION:
		for side in range(2): cohesion[side]=clampf(cohesion[side]+ControllerRules.party_bonus(lobby,profiles,side),0.05,1.0)
	elif profiles.size() == 10:
		cohesion[0] = clampf(cohesion[0] + float(lobby.get("friend_cohesion", 0.0)), 0.05, 1.0)
		var party: Array = lobby.get("party_ids", [])
		for i in range(1, 5):
			if party.has(profiles[i].get("id", "")):
				cohesion[0] = minf(1.0, cohesion[0] + 0.10)
	if lobby.has("role_plan_ours"):
		for side in range(2):
			var plan: Dictionary = lobby["role_plan_ours" if side==0 else "role_plan_theirs"]
			cohesion[side] = clampf(cohesion[side]-float(plan["friction"])*0.035+float(plan.get("commitment", 0.0))*0.10,0.05,1.0)
			morale[side] = clampf(float(plan.get("commitment", 0.0))*2.0, -3.0, 3.0)
			for i in range(side * 5, side * 5 + 5):
				var reaction: Dictionary = plan.get("reactions", {}).get(board[i]["id"], {})
				players[i]["form"] = float(players[i]["form"]) + float(reaction.get("commitment", 0.0)) * 2.0
	starts_ct = rng.randf() >= 0.5
	result = {"engine_version": 2, "performance_model": 5, "position_model": CTPositions.VERSION, "won": false, "lobby": lobby, "our_score": 0, "enemy_score": 0, "opponent": opponent, "opponent_tier": tier, "opponent_elo": enemy_elo, "map": map_name, "elo_delta": 0, "player_rating": 0.0, "mvp": "", "mvp_index": 0, "rounds": [], "our_kills": 0, "enemy_kills": 0, "scoreboard": board, "combat_flow_version": 3}
	result["round_balance_model"] = round_balance_model
	result["rating_model_version"] = rating_model_version
	result["overtime_rules_version"] = overtime_rules_version
	match_chat_state=MatchChat.begin(result,lobby,incident_seed)
	_reset_match_constants()
	if int(meta_snapshot["serial"])>0: result["cs_meta_version"]=int(meta_snapshot["serial"])
	if lobby.has("role_plan_ours"):
		if compact_start and compact_live_role_search:
			var ours:=RoleSystem.live_team_powers(lobby["ours"],lobby["role_plan_ours"])
			var theirs:=RoleSystem.live_team_powers(lobby["theirs"],lobby["role_plan_theirs"])
			result["role_advantage_ct"]=ours[0]-theirs[1]
			result["role_advantage_t"]=ours[1]-theirs[0]
		else:
			result["role_advantage_ct"] = RoleSystem.team_power(lobby["ours"],lobby["role_plan_ours"],true)-RoleSystem.team_power(lobby["theirs"],lobby["role_plan_theirs"],false)
			result["role_advantage_t"] = RoleSystem.team_power(lobby["ours"],lobby["role_plan_ours"],false)-RoleSystem.team_power(lobby["theirs"],lobby["role_plan_theirs"],true)
	return result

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
func _round_terms(i: int, step: int, ct: bool, weapon: String, phase: int) -> Array[float]:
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
	var terms: Array[float] = [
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
	]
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

func _event(events: Array, kind: String, actor: int, target: int, message: String, extra: Dictionary = {}) -> void:
	var e := {"type": kind, "actor": actor, "target": target, "text": message}
	if not extra.is_empty(): e.merge(extra)
	events.append(e)

func send_match_chat(text: String,channel: String) -> bool:
	if finished or result.is_empty(): return false
	return MatchChat.player_message(match_chat_state,result,text,channel)

func play_round(tactic: String = "AUTO_META", buy_mode: String = "AUTO") -> Dictionary:
	if finished or result.is_empty():
		return {}
	var automatic:=tactic=="AUTO_META"
	if tactic=="AUTO_META" and int(meta_snapshot.get("serial",0))>0:
		tactic=CSMeta.pick_tactic(meta_snapshot,rng)
	if not TACTICS.has(tactic):
		tactic = "BALANCED"
	if not BUY_MODES.has(buy_mode):
		buy_mode = "AUTO"
	var index: int = result["rounds"].size()
	var our_ct := ScoreRules.ct_side(starts_ct,index,overtime_rules_version)
	var ct_team := 0 if our_ct else 1
	var t_team := 1 - ct_team
	var pistol := ScoreRules.pistol(index,overtime_rules_version)
	if pistol:
		_reset_economy(800)
	elif ScoreRules.overtime_reset(index,overtime_rules_version):
		_reset_economy(10000)
	var enemy_tactic: String = CSMeta.pick_tactic(meta_snapshot,rng)
	# Buying decisions and the round report use the same pre-purchase totals.
	var budgets: Array = [_team_budget(0), _team_budget(1)]
	var plans: Array[String] = [_auto_plan(0, pistol,budgets[0]) if buy_mode == "AUTO" else buy_mode, _auto_plan(1, pistol,budgets[1])]
	if pistol and buy_mode != "SAVE":
		plans[0] = "PISTOL"
	# Only legacy replay retains the historical forced decider. MR15 always plays real rounds.
	var emergency := overtime_rules_version < ScoreRules.CURRENT and index >= MAX_REGULAR_OVERTIME_INDEX
	if emergency and decider_team < 0:
		decider_team = 0 if our_elo >= enemy_elo else 1
	var buys: Array = []
	var events: Array = []
	_activate_grief(index+1,events)
	var deltas: Array[Dictionary] = []
	var alive: Array = [[0, 1, 2, 3, 4], [5, 6, 7, 8, 9]]
	var team_buy: Array[int] = [0, 0]
	var team_rifles: Array[int] = [0, 0]
	for i in range(10):
		var team_index := 0 if i < 5 else 1
		var buy: Dictionary = _buy(i, plans[team_index], pistol, team_index == ct_team)
		buys.append(buy)
		team_buy[team_index] += int(buy["spent"])
		team_rifles[team_index] += int(str(buy["weapon"]) in ["RIFLE", "AWP"])
		deltas.append({"kills": 0, "deaths": 0, "assists": 0, "damage": 0, "headshots": 0, "multi": 0, "kas": 0, "traded": false})
	var captain: Array[float]=[0.0,0.0]
	if round_balance_model>=RoundV4.VERSION:
		var reuse_captains:=_use_owned_live_factors()
		if reuse_captains and _live_captains.is_empty():
			for side in range(2): _live_captains.append(RoundV4.captain_quality(players,result["scoreboard"],side))
		for side in range(2):
			captain[side]=_live_captains[side] if reuse_captains else RoundV4.captain_quality(players,result["scoreboard"],side)
			var utility_count:=0
			for i in range(side*5,side*5+5): utility_count+=int(players[i]["utility"])
			if side==0 and automatic: tactic=RoundV4.choose_tactic(captain[side],side==ct_team,team_rifles[side],team_rifles[1-side],utility_count,rng.randf(),CSMeta.pick_tactic(meta_snapshot,rng))
			if side==1: enemy_tactic=RoundV4.choose_tactic(captain[side],side==ct_team,team_rifles[side],team_rifles[1-side],utility_count,rng.randf(),enemy_tactic)
	var site := "A" if rng.randf() < 0.5 else "B"
	_event(events, "buy", -1, -1, "BUY · %s $%d vs %s $%d · %s" % [plans[0], team_buy[0], plans[1], team_buy[1], tactic])
	var planted := false
	var plant_step := -1
	var winner := -1
	var reason := ""
	var clutch: Array[int] = [-1, -1]
	var trace := PackedFloat64Array()
	if native_round_enabled and NativeRound.available():
		if _native_round==null: _native_round=NativeRound.new()
		trace = _native_round.run(self,ct_team,tactic,enemy_tactic,emergency,captain,site)
	if not trace.is_empty():
		native_round_count+=1
		_apply_native_trace(trace,site,events,deltas,alive)
		winner=int(trace[0])
		reason=NativeRound.REASONS[int(trace[1])]
		planted=bool(trace[2])
		clutch.assign([int(trace[3]),int(trace[4])])
		plant_step=int(trace[5])
	else:
		# The optional GPU wave generator splits phase preparation from
		# completion. No round-local cache flag may cross that cut.
		var live_factors:=_use_owned_live_factors()
		var last_killer := -1
		var last_loser := -1
		var last_victim := -1
		var step := 0
		var opening_resolved := false
		# Gear, morale and form are constant inside a round except spent utility.
		# _power changes with the early/mid/late step bucket and utility count.
		# Keep the exact original calculation and invalidate only when necessary.
		var power_keys: Array[int] = []
		var cached_powers: Array[float] = []
		var powers: Array[float] = []
		var contacts: Array[float] = []
		power_keys.resize(10)
		power_keys.fill(-1)
		cached_powers.resize(10)
		powers.resize(10)
		contacts.resize(10)
		# Attributes do not change during a round; only alive lists, equipment,
		# utility and counters do. Lazily cache the pure support calculation.
		if live_factors and _live_contacts.is_empty():
			for i in range(10):
				_live_contacts.append({})
				_live_headshots.append({})
			_live_support.resize(10)
			_live_support.fill(-1.0)
		var support_quality: Array[float] = []
		if live_factors:
			support_quality=_live_support
		else:
			support_quality.resize(10)
			support_quality.fill(-1.0)
		var assist_candidates: Array = []
		var assist_weights: Array[float] = []
		assist_weights.resize(10)
		var trade_weights: Array[float] = []
		if chemistry_active: trade_weights.resize(10)
		var site_terms := PackedFloat64Array()
		while winner == -1:
			if alive[0].is_empty() or alive[1].is_empty():
				if alive[ct_team].is_empty():
					winner = t_team
					reason = "ELIMINATION"
				elif planted:
					var defuser: int = alive[ct_team][0]
					for member in alive[ct_team]:
						if players[member]["kit"]:
							defuser = member
							break
					if round_balance_model>=RoundV4.VERSION: defuser=RoundV4.defuser(alive[ct_team],players)
					if step - plant_step <= (4 if players[defuser]["kit"] else 3):
						winner = ct_team
						reason = "DEFUSE"
						_event(events, "defuse", defuser, -1, "%s defused · %s site" % [_name(defuser), site])
					else:
						winner = t_team
						reason = "BOMB EXPLODED"
						_event(events, "explode", -1, -1, "Bomb exploded · %s site" % site)
				else:
					winner = ct_team
					reason = "ELIMINATION"
				break
			# A plant is a real objective: subsequent eliminations alone may not win the round.
			var t_tactic: String = tactic if t_team == 0 else enemy_tactic
			var plant_chance := clampf((0.42 if t_tactic == "FAST" else (0.28 if t_tactic == "DEFAULT" else 0.34)) + 0.065 * float(alive[t_team].size() - alive[ct_team].size()), 0.08, 0.75)
			if round_balance_model>=RoundV4.VERSION and not planted:
				var utility_count:=0
				for member in alive[t_team]: utility_count+=int(players[member]["utility"])
				if site_terms.is_empty():
					site_terms=RoundV4.site_cover_terms(str(result["map"]).to_upper(),site,alive[ct_team],players,result["scoreboard"])
				plant_chance=RoundV4.plant_chance(t_tactic,alive[t_team].size(),alive[ct_team].size(),utility_count,captain[t_team],captain[ct_team])+RoundV4.site_access_from_terms(alive[ct_team],site_terms)
				plant_chance=clampf(plant_chance,0.08,0.75)
			if not emergency and not planted and step >= (3 if round_balance_model>=RoundV4.VERSION else 2) and rng.randf() < plant_chance:
				var planter: int = RoundV4.planter(alive[t_team],players,result["scoreboard"]) if round_balance_model>=RoundV4.VERSION else int(alive[t_team].back())
				planted = true
				plant_step = step
				_event(events, "plant", planter, -1, "%s planted · %s site" % [_name(planter), site])
				players[planter]["money"] = mini(16000, int(players[planter]["money"]) + 300)
			if planted and step - plant_step >= 4:
				winner = t_team
				reason = "BOMB EXPLODED"
				_event(events, "explode", -1, -1, "Bomb exploded · %s site" % site)
				break
			if not emergency and planted and alive[ct_team].size() <= 2 and alive[t_team].size() >= alive[ct_team].size() + 2 and step - plant_step >= 2:
				var valuable := false
				for member in alive[ct_team]:
					if str(players[member]["weapon"]) in ["RIFLE", "AWP"]:
						valuable = true
				if valuable and rng.randf() < (RoundV4.save_chance(alive[ct_team],alive[t_team].size(),players,captain[ct_team]) if round_balance_model>=RoundV4.VERSION else 0.65):
					for member in alive[ct_team]:
						_event(events, "save", member, -1, "%s saved %s" % [_name(member), players[member]["weapon"]])
					winner = t_team
					reason = "BOMB EXPLODED"
					_event(events, "explode", -1, -1, "CT saved equipment · bomb exploded")
					break
			if not emergency and not planted and step >= ROUND_TIMER_START_KILLS and rng.randf() < ROUND_TIMER_EXPIRE_CHANCE:
				winner = ct_team
				reason = "TIME EXPIRED"
				_event(events, "time", -1, -1, "Round timer expired")
				break
			for side in range(2):
				if alive[side].size() == 1 and alive[1 - side].size() >= 2:
					clutch[side] = int(alive[side][0])
			var phase := 0 if step < 3 else (1 if step < 4 else 2)
			for side in range(2):
				for member in alive[side]:
					var i := int(member)
					var key := phase * 8 + int(players[i]["utility"])
					var team_tactic: String=tactic if side==0 else enemy_tactic
					if not power_cache_enabled or power_keys[i] != key:
						power_keys[i] = key
						cached_powers[i] = _round_power(i, step, side == ct_team, team_tactic)
						contacts[i] = _owned_live_contact(i,step,side==ct_team,team_tactic,phase) if live_factors else _round_contact(i,step,side==ct_team,team_tactic,str(players[i]["weapon"]))
					var power := cached_powers[i]
					if alive[side].size() == 1:
						power += float(players[i]["development"]["attributes"]["clutch"]) * 0.12
					powers[i] = power
			var first: int = _pick(alive[0], contacts)
			var second: int = _pick(alive[1], contacts)
			var numbers := float(alive[0].size() - alive[1].size())
			var chance: float = _duel_chance(powers[first],powers[second],numbers)
			var killer := first if rng.randf() < chance else second
			var victim := second if killer == first else first
			var trade := false
			if last_killer >= 0 and last_loser >= 0 and not alive[last_loser].is_empty() and alive[1 - last_loser].has(last_killer) and rng.randf() < MatchPerformanceModel.trade_chance(cohesion[last_loser],float(players[int(alive[last_loser][0])]["development"]["attributes"]["communication"]),alive[last_loser].size()) * _trade_factor(last_victim,alive[last_loser]):
				var trader := _trade_pick(alive[last_loser], contacts,last_victim,trade_weights)
				var trade_numbers := float(alive[last_loser].size()-alive[1-last_loser].size())
				var retaliation := _duel_chance(powers[trader],powers[last_killer],trade_numbers)
				if rng.randf() < clampf(retaliation*MatchPerformanceModel.trade_exposure(str(players[last_killer]["playing_style"]))*(RoundV4.trade_exposure(players[last_killer]["development"]["attributes"],str(players[last_killer]["weapon"])) if round_balance_model>=RoundV4.VERSION else 1.0),0.03,0.97):
					killer = trader
					victim = last_killer
					trade = true
			# Extremely long overtime is bounded without fabricating scoreboard kills.
			# The emergency decider uses the stronger roster's duel advantage.
			if emergency:
				killer = first if decider_team == 0 else second
				victim = second if decider_team == 0 else first
				trade = false
			var attacking := 0 if killer < 5 else 1
			var defending := 1 - attacking
			var helper := -1
			var utility := false
			var flash := false
			if round_balance_model>=RankedModel.VERSION:
				# One opportunity for a joint action, not one roll per teammate.
				var count:=0
				var quality:=0.0
				for member in alive[attacking]:
					if member==killer: continue
					count+=1
					var support_index := int(member)
					if support_quality[support_index]<0.0:
						support_quality[support_index]=RankedModel.support_quality(players[support_index]["development"]["attributes"])
					quality+=support_quality[support_index]
				if count>0 and rng.randf()<RankedModel.assist_chance(quality/float(count),count,cohesion[attacking],trade):
					assist_candidates.clear()
					for member in alive[attacking]:
						if member==killer: continue
						var candidate:=int(member)
						assist_candidates.append(candidate)
						# Every candidate was visited in the quality pass immediately above.
						# _pick reads only these freshly written indices, not unused weights.
						assist_weights[candidate]=RankedModel.assist_weight_from_quality(support_quality[candidate],int(players[candidate]["utility"]),str(result["scoreboard"][candidate]["role"]),_pair_factor(killer,candidate))
					helper=_pick(assist_candidates,assist_weights)
					var attrs: Dictionary=players[helper]["development"]["attributes"]
					var role: String=str(result["scoreboard"][helper]["role"])
					utility=int(players[helper]["utility"])>0 and rng.randf()<RankedModel.utility_chance(attrs,role)
					if utility:
						players[helper]["utility"]-=1
						flash=rng.randf()<RankedModel.flash_chance(attrs,role)
			else:
				for member in alive[attacking]:
					var support_bonus: float = 0.22+float(players[member]["role_skill"])*0.002 if result["scoreboard"][member]["role"]=="SUPPORT" else 0.0
					if member != killer and int(players[member]["utility"]) > 0 and rng.randf() < (0.10 + float(players[member]["development"]["attributes"]["utility"]) * 0.005 + support_bonus)*_pair_factor(killer,int(member)):
						helper = member
						players[member]["utility"] -= 1
						utility = true
						flash = str(result["scoreboard"][member]["role"]) == "SUPPORT" or rng.randf() < 0.35
						break
				if helper == -1 and alive[attacking].size() > 1 and rng.randf() < 0.31:
					var candidates: Array = alive[attacking].duplicate()
					candidates.erase(killer)
					var weighted := false
					var legacy_assist_weights: Array[float]=[]
					if chemistry_active:
						legacy_assist_weights.resize(10)
						legacy_assist_weights.fill(1.0)
						for member in candidates:
							legacy_assist_weights[int(member)]=_pair_factor(killer,int(member))
							weighted=weighted or not is_equal_approx(legacy_assist_weights[int(member)],1.0)
					helper = _pick(candidates,legacy_assist_weights) if weighted else int(candidates[rng.randi_range(0,candidates.size()-1)])
			var weapon := str(players[killer]["weapon"])
			var condition := float(players[killer]["condition_power"])
			var headshot_chance := _owned_live_headshot(killer,weapon,condition) if live_factors else _cheat_headshot(killer,weapon,condition)
			# Restore the proven lethal-duel cadence: one selected contact resolves a kill.
			var damage := 0 if helper < 0 or flash else rng.randi_range(22 if round_balance_model < 3 else 41,38 if round_balance_model < 3 else 65)
			var hs := rng.randf() < headshot_chance
			if trade and last_victim >= 0:
				deltas[last_victim]["traded"]=true
				pair_trades[_pair_index(killer,last_victim)]+=1
			if helper >= 0:
				pair_assists[_pair_index(killer,helper)]+=1
				deltas[helper]["assists"]+=1
				deltas[helper]["damage"]+=damage
				_event(events,"flash" if flash else ("grenade" if utility else "assist"),helper,victim,"%s · %s on %s"%[_name(helper),"flash support" if flash else ("utility pressure" if utility else "damage assist"),_name(victim)],{"damage":damage})
			var ac_mode := str(players[killer].get("ac_mode",""))
			if not ac_mode.is_empty():
				var account := str(result["scoreboard"][killer]["id"])
				var signal_row: Dictionary = private_ac_events.get(account,{"mode":ac_mode,"assisted":0})
				signal_row["assisted"]=int(signal_row["assisted"])+1
				private_ac_events[account]=signal_row
			if not opening_resolved:
				var opening_board: Array = result["scoreboard"]
				opening_board[killer]["opening_win"]=int(opening_board[killer].get("opening_win",0))+1
				opening_board[victim]["opening_loss"]=int(opening_board[victim].get("opening_loss",0))+1
				opening_resolved=true
			deltas[killer]["kills"]+=1
			deltas[killer]["damage"]+=100-damage
			deltas[victim]["deaths"]+=1
			deltas[killer]["headshots"]+=int(hs)
			for mate in alive[defending]:
				if int(mate)!=victim: pair_opportunities[_pair_index(victim,int(mate))]+=1
			alive[defending].erase(victim)
			players[killer]["money"]=mini(16000,int(players[killer]["money"])+(100 if weapon=="AWP" else (600 if weapon=="SMG" else 300)))
			_event(events,"kill",killer,victim,"%s > %s · %s%s%s"%[_name(killer),_name(victim),weapon," · HS" if hs else ""," · TRADE" if trade else ""],{"damage":100-damage,"headshot":hs,"trade":trade,"weapon":weapon})
			last_killer=killer
			last_loser=defending
			last_victim=victim
			step+=1
	if winner == t_team and planted and reason == "ELIMINATION":
		reason = "BOMB EXPLODED"
		_event(events, "explode", -1, -1, "Site secured · bomb exploded")
	if clutch[winner] >= 0 and alive[winner].has(clutch[winner]):
		_event(events, "clutch", clutch[winner], -1, "%s converted a clutch" % _name(clutch[winner]))
	_event(events, "round_end", -1, -1, "%s win · %s" % ["CT" if winner == ct_team else "T", reason])
	var round_kills: Array[int] = [0, 0]
	var board: Array = result["scoreboard"]
	# Both native and fallback paths have produced the same ordered ledger here.
	var rating_v2:=rating_model_version==RatingV2.CURRENT
	var flat_rating:=rating_v2 and owned_live_context and flat_live_rating
	var rating_contributions: Array=[]
	if flat_rating:
		_live_round_contributions=RatingV2.round_contributions_flat(events,buys,winner,_live_round_contributions)
	elif rating_v2:
		rating_contributions=RatingV2.round_contributions(events,buys,winner)
	var batch_rating:=rating_v2 and OS.get_environment("NR_ENABLE_NATIVE_BATCH_RATING")=="1"
	for side in range(2):
		if side == winner:
			loss_streak[side] = maxi(0, loss_streak[side] - 1)
			morale[side] = clampf(morale[side]*0.75 + (0.85 if round_balance_model==1 else 0.50), -4.0, 4.0)
		else:
			loss_streak[side] = mini(5, loss_streak[side] + 1)
			morale[side] = clampf(morale[side]*0.75 - (0.85 if round_balance_model==1 else 0.50), -4.0, 4.0)
		var reward := (3500 if reason in ["DEFUSE", "BOMB EXPLODED"] else 3250) if side == winner else 1400 + 500 * maxi(0, loss_streak[side] - 1)
		if side == t_team and side != winner and planted:
			reward += 800
		for i in range(side * 5, side * 5 + 5):
			var d: Dictionary = deltas[i]
			d["multi"] = int(int(d["kills"]) >= 2)
			d["kas"] = int(int(d["kills"]) > 0 or int(d["assists"]) > 0 or int(d["deaths"]) == 0 or bool(d["traded"]) or clutch[side] == i and winner == side)
			round_kills[side] += int(d["kills"])
			for key in COUNTERS:
				board[i][key] += int(d[key])
			board[i]["rounds"] = index + 1
			if flat_rating:
				board[i]["impact_points"]+=_live_round_contributions[i]
				board[i]["team_points"]+=_live_round_contributions[10+i]
				board[i]["objective_points"]+=_live_round_contributions[20+i]
			elif rating_v2:
				for field in RatingV2.FIELDS: board[i][field]+=rating_contributions[i][field]
			if not batch_rating: board[i]["rating"] = _rating(board[i], index + 1)
			var p: Dictionary = players[i]
			p["saved"] = alive[side].has(i)
			var payout: int = 0 if side == t_team and side != winner and reason == "TIME EXPIRED" and bool(p["saved"]) else reward
			p["money"] = mini(16000, int(p["money"]) + payout)
			var legacy_momentum := round_balance_model==1
			var momentum_per_kd := ROUND_MOMENTUM_LEGACY_PER_KD if legacy_momentum else ROUND_MOMENTUM_PER_KD
			var momentum_limit := ROUND_MOMENTUM_LEGACY_LIMIT if legacy_momentum else ROUND_MOMENTUM_LIMIT
			p["form"] = clampf(float(p["form"]) * ROUND_MOMENTUM_DECAY + float(int(d["kills"]) - int(d["deaths"])) * momentum_per_kd, -momentum_limit, momentum_limit)
			buys[i]["reward"] = payout
			buys[i]["saved"] = p["saved"]
			buys[i]["cash_end"] = p["money"]
	if batch_rating:
		var ratings:=RatingV2.calculate_board(board,index+1)
		for i in range(board.size()): board[i]["rating"]=ratings[i]
	score[winner] += 1
	var note := reason
	if not pistol and team_rifles[winner] <= 1 and team_rifles[1 - winner] >= 3:
		note = "ECO UPSET · " + note
	if clutch[winner] >= 0 and alive[winner].has(clutch[winner]):
		note = "CLUTCH · " + note
	var entry := {"number": index + 1, "winner": "YOU" if winner == 0 else "OPPONENT", "our_score": score[0], "enemy_score": score[1], "side": "CT" if our_ct else "T", "note": note, "our_kills": round_kills[0], "enemy_kills": round_kills[1], "events": events, "purchases": buys, "player_rounds": deltas, "tactic": tactic, "buy_mode": buy_mode, "buy_plans": plans, "team_budgets": budgets, "alive_counts": [alive[0].size(), alive[1].size()], "reason": reason, "morale": morale.duplicate(), "site": site}
	if round_balance_model>=RoundV4.VERSION:
		entry["enemy_tactic"]=enemy_tactic
		entry["captain_quality"]=captain
		entry["plant_step"]=plant_step
	# LIVE snapshots borrow completed rows while an independent worker appends
	# the next one. Never mutate an earlier row or the owned lobby here.
	result["rounds"].append(entry)
	_check_incident()
	result["our_score"] = score[0]
	result["enemy_score"] = score[1]
	result["our_kills"] += round_kills[0]
	result["enemy_kills"] += round_kills[1]
	result["player_rating"] = board[human_board_index]["rating"]
	finished = ScoreRules.finished(score[0], score[1], overtime_rules_version)
	MatchChat.advance(match_chat_state,result,entry,finished)
	if finished:
		_finish()
	return entry

# Apply the ordered native combat trace before the common round settlement.
func _apply_native_trace(trace:PackedFloat64Array,site:String,events:Array,deltas:Array,alive:Array) -> void:
	var last := -1
	var opening_resolved := false
	for at in range(6,trace.size(),7):
		var k := int(trace[at])
		var a := int(trace[at+1])
		match k:
			2:
				_event(events,"plant",a,-1,"%s planted · %s site"%[_name(a),site])
				players[a]["money"]=mini(16000,int(players[a]["money"])+300)
			3: _event(events,"defuse",a,-1,"%s defused · %s site"%[_name(a),site])
			4: _event(events,"explode",-1,-1,"Bomb exploded · %s site"%site)
			5: _event(events,"save",a,-1,"%s saved %s"%[_name(a),players[a]["weapon"]])
			6: _event(events,"explode",-1,-1,"CT saved equipment · bomb exploded")
			7: _event(events,"time",-1,-1,"Round timer expired")
			8,9:
				var victim := int(trace[at+2])
				var helper := int(trace[at+3])
				var flags := int(trace[at+4])
				var damage := int(trace[at+5])
				var utility := bool(flags&1)
				var flash := bool(flags&2)
				if helper>=0 and utility:
					players[helper]["utility"]=maxi(0,int(players[helper]["utility"])-1)
					_event(events,"flash" if flash else "grenade",helper,victim,"%s · %s on %s"%[_name(helper),"flash support" if flash else "utility pressure",_name(victim)],{"damage":0})
				if k==8:
					deltas[a]["damage"]+=damage
					if bool(flags&16):
						_event(events,"hit",a,victim,"%s returned fire on %s for %d damage · both disengaged"%[_name(a),_name(victim),damage],{"damage":damage,"return_fire":true,"weapon":players[a]["weapon"]})
					else:
						_event(events,"hit",a,victim,"%s hit %s for %d damage · target fell back"%[_name(a),_name(victim),damage],{"damage":damage,"headshot":bool(flags&4),"weapon":players[a]["weapon"],"helper":helper,"flash":flash})
				else:
					_event(events,"miss",a,victim,"%s fired at %s · missed, both players repositioned"%[_name(a),_name(victim)],{"weapon":players[a]["weapon"],"helper":helper,"flash":flash})
				last=-1
			1:
				var victim := int(trace[at+2])
				var helper := int(trace[at+3])
				var flags := int(trace[at+4])
				var damage := int(trace[at+5])
				var trade := bool(flags&8)
				var hs := bool(flags&4)
				var utility := bool(flags&1)
				var flash := bool(flags&2)
				if trade:
					deltas[last]["traded"]=true
					pair_trades[_pair_index(a,last)]+=1
				if helper>=0:
					if utility: players[helper]["utility"]=maxi(0,int(players[helper]["utility"])-1)
					pair_assists[_pair_index(a,helper)]+=1
					deltas[helper]["assists"]+=1
					deltas[helper]["damage"]+=damage
					_event(events,"flash" if flash else ("grenade" if utility else "assist"),helper,victim,"%s · %s on %s"%[_name(helper),"flash support" if flash else ("utility pressure" if utility else "damage assist"),_name(victim)],{"damage":damage})
				var p: Dictionary = players[a]
				var ac_mode := str(p.get("ac_mode",""))
				var board: Array = result["scoreboard"]
				if not ac_mode.is_empty():
					var account := str(board[a]["id"])
					var signal_row: Dictionary = private_ac_events.get(account,{"mode":ac_mode,"assisted":0})
					signal_row["assisted"]=int(signal_row["assisted"])+1
					private_ac_events[account]=signal_row
				if not opening_resolved:
					board[a]["opening_win"]=int(board[a].get("opening_win",0))+1
					board[victim]["opening_loss"]=int(board[victim].get("opening_loss",0))+1
					opening_resolved=true
				deltas[a]["kills"]+=1
				deltas[a]["damage"]+=100-damage
				deltas[victim]["deaths"]+=1
				deltas[a]["headshots"]+=int(hs)
				var defending := int(victim>=5)
				for mate in alive[defending]:
					if int(mate)!=victim: pair_opportunities[_pair_index(victim,int(mate))]+=1
				alive[defending].erase(victim)
				p["money"]=mini(16000,int(p["money"])+(100 if p["weapon"]=="AWP" else (600 if p["weapon"]=="SMG" else 300)))
				_event(events,"kill",a,victim,"%s > %s · %s%s%s"%[_name(a),_name(victim),p["weapon"]," · HS" if hs else ""," · TRADE" if trade else ""],{"damage":100-damage,"headshot":hs,"trade":trade,"weapon":p["weapon"]})
				last=victim

# One confirmed event per map; never infer malicious intent from poor stats.
func _activate_grief(round_no: int,events: Array) -> void:
	if grief_plan.is_empty() or int(grief_plan["round"])!=round_no: return
	var actor:=int(grief_plan["actor"])
	var victim:=int(grief_plan["target"])
	if bool(players[actor].get("grief_protected",true)): return
	var a: Dictionary=result["scoreboard"][actor]
	var t: Dictionary=result["scoreboard"][victim]
	if int(a["team"])!=int(t["team"]): return
	players[actor]["condition_power"]=float(players[actor]["condition_power"])-float(grief_plan["penalty"])
	var side:=int(a["team"])
	cohesion[side]=maxf(0.05,cohesion[side]-0.18)
	a["grief_target"]=str(t["id"])
	a["grief_target_name"]=str(t["name"])
	a["grief_round"]=round_no
	t["griefed_by"]=str(a["id"])
	t["griefed_by_name"]=str(a["name"])
	_event(events,"grief",actor,victim,"%s · GRIEFING → %s"%[a["name"],t["name"]])
	grief_plan={}

# Separate deterministic incident rolls from competitive combat RNG.
# A pending human conflict waits until the live matchroom presents the dialog.
func _check_incident() -> void:
	if not incident_pending.is_empty(): return
	var events: Array = result.get("incidents",[])
	var board: Array = result.get("scoreboard",[])
	var found := Incidents.candidate(board,[score[0],score[1]],result["rounds"].size(),incident_seed,events,interactive_incidents,[],owned_live_context and fast_live_incident_ranks)
	if found.is_empty(): return
	var speaker := str(found["speaker"])
	var target := str(found["target"])
	if speaker.is_empty() or target.is_empty() or speaker==target: return
	var frozen: Dictionary=result.get("lobby",{})
	var new_policy:=bool(frozen.get("ranked_grief_v1",false)) or not str(frozen.get("pro_tier","")).is_empty()
	if new_policy and target!="you" and bool(players[int(found["target_index"])].get("grief_protected",false)):
		found["grief_forbidden"]=true
	# Only the addressee chooses a response. An NPC answers the player
	# through the same deterministic rules as any other teammate.
	if interactive_incidents and target=="you":
		incident_pending = found
		return
	resolve_incident(found,Incidents.automatic(found,incident_seed))

func resolve_incident(event: Dictionary,action: String) -> void:
	if event.is_empty() or not action in Incidents.ACTIONS: return
	if result.get("incidents",[]).size()>=Incidents.MAX_EVENTS: return
	var index := int(event.get("target_index",-1))
	var speaker_index := int(event.get("speaker_index",-1))
	if index<0 or index>=players.size() or speaker_index<0 or speaker_index>=players.size(): return
	var side := int(event.get("side",-1))
	if side<0 or side>1 or int(result["scoreboard"][index].get("team",-1))!=side: return
	# NPC professionals may disagree, but never choose intentional sabotage.
	var frozen: Dictionary=result.get("lobby",{})
	var new_policy:=bool(frozen.get("ranked_grief_v1",false)) or not str(frozen.get("pro_tier","")).is_empty()
	if new_policy and action=="GRIEF" and str(result["scoreboard"][index]["id"])!="you" and bool(players[index].get("grief_protected",false)):
		action="FOCUS"
	var effects := Incidents.effect(action)
	var incident_momentum_limit := ROUND_MOMENTUM_LEGACY_LIMIT if round_balance_model==1 else ROUND_MOMENTUM_LIMIT
	players[index]["form"] = clampf(float(players[index]["form"])+float(effects["form"]),-incident_momentum_limit,incident_momentum_limit)
	cohesion[side] = clampf(cohesion[side]+float(effects["cohesion"]),0.05,1.0)
	var resolved := event.duplicate(true)
	resolved["action"] = action
	resolved["effects"] = effects.duplicate(true)
	var previous: Array = result.get("incidents",[])
	previous.append(resolved)
	result["incidents"] = previous
	incident_history = previous
	incident_pending = {}
func _rating(p: Dictionary, count: int) -> float:
	if rating_model_version==RatingV2.CURRENT: return RatingV2.calculate(p,count)
	return RatingModel.calculate(float(p["kills"]),float(p["deaths"]),float(p["assists"]),float(p["kas"])/maxf(1.0,count),count)

func _finish() -> void:
	if not private_ac_events.is_empty(): result["anticheat_evidence"]=private_ac_events.duplicate(true)
	var evidence: Array=[]
	for side in range(2):
		for i in range(side*5,side*5+5):
			for j in range(i+1,side*5+5):
				var index := _pair_index(i,j)
				evidence.append([i,j,pair_opportunities[index],pair_trades[index],pair_assists[index]])
	result["chemistry_evidence"]=evidence
	var won: bool = score[0] > score[1]
	var expected: float = 1.0 / (1.0 + pow(10.0, float(enemy_elo - our_elo) / 400.0))
	var delta := clampi(roundi(32.0 * ((1.0 if won else 0.0) - expected)), -32, 32)
	var lobby: Dictionary = result["lobby"]
	if not lobby.is_empty():
		delta = FaceitWorld.reward(float(lobby["our_avg"]), float(lobby["enemy_avg"]), won, bool(lobby.get("mixed_party",false)))
	var board: Array = result["scoreboard"]
	var mvp_index := 0
	for i in range(1, board.size()):
		if float(board[i]["rating"]) > float(board[mvp_index]["rating"]):
			mvp_index = i
	result["won"] = won
	result["elo_delta"] = delta
	result["mvp_index"] = mvp_index
	result["mvp"] = "YOU" if str(board[mvp_index]["id"])=="you" else str(board[mvp_index]["name"])

func _opponent_name(tier: String) -> String:
	var pools := {"ROOKIE": ["DUST RUNNERS", "NO SCOPE", "ECO WARRIORS", "LAST BULLET"], "SEMI-PRO": ["STACK TRACE", "NIGHT SHIFT", "MID CONTROL", "PIXEL PEAK"], "T3": ["POLAR CIRCUIT", "LOWBUY CLUB", "NORTHSTAR"], "T2": ["VANTA", "COLDFRONT", "ZERO HOUR"], "T1": ["NOVA PROTOCOL", "AURORA FIVE", "VERTEX"]}
	var names: Array = pools.get(tier, pools["ROOKIE"])
	return str(names[rng.randi_range(0, names.size() - 1)])
