extends RefCounted

const QualificationIdentity = preload("res://scripts/identity_qualification.gd")
const AmateurRoster = preload("res://scripts/amateur_roster.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Agents = preload("res://scripts/career_agents.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Network = preload("res://scripts/career_network.gd")
const Respect = preload("res://scripts/player_respect.gd")
const ProStats = preload("res://scripts/pro_stats.gd")
const DynamicCareer = preload("res://scripts/dynamic_career.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const GameData = preload("res://scripts/game_data.gd")
const Roles = preload("res://scripts/role_system.gd")
const Review = preload("res://scripts/club_scout_review.gd")
const ScoutDesk = preload("res://scripts/club_scout_record.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const TIERS := ["T3", "T2", "T1"]
const MIN_MATCHES := [15, 15, 20]
const MIN_SKILL := [55, 70, 85]
const SALARY := [140, 700, 2100]
const TERM := [56, 84, 112]

# Runtime dependencies prevent a partially compiled script from poisoning contract data.
static func _life_script():
	return load("res://scripts/living_world.gd")

static func _simulator_script():
	return load("res://scripts/match_simulator.gd")

static func _world_script():
	return load("res://scripts/faceit_world.gd")

static func _market_script():
	return load("res://scripts/club_market.gd")

static func fresh() -> Dictionary:
	return ContractData.fresh()

static func state(c: Dictionary) -> Dictionary:
	return ContractData.state(c)

static func profile_link_ready(c: Dictionary) -> bool:
	Accounts.state(c)
	return LinkConnections.own_has_connection(c)

static func team(tag: String, c: Dictionary = {}) -> Dictionary:
	if not c.is_empty():
		_world_script().ensure_world(c)
		_market_script().state(c)
		return _life_script().scene_team(c,tag)
	return GameData.scene_club(tag)

static func status(c: Dictionary) -> String:
	return ContractData.status(c)

static func note(c: Dictionary, message: String,notify: bool=true) -> void:
	var events: Array = state(c)["events"]
	events.push_front("DAY %d  ·  %s" % [int(c["day"]), message])
	while events.size() > 30:
		events.pop_back()
	if notify: Mail.note(c,message)

static func assessment(c: Dictionary, tier: int) -> Dictionary:
	var s := state(c)
	var dev := Attributes.ensure(c)
	var role := Roles.player_data(c)
	# Admission is the same career stage as before. Do not silently use a
	# different account after a primary transfer, or count corrupt rows.
	var samples: Array[float] = []
	if tier==0:
		var recent: Variant=Accounts.value(c,"main","faceit_history",[])
		if recent is Array:
			for i in range(maxi(0,recent.size()-Review.RANKED_WINDOW),recent.size()):
				var row: Variant=recent[i]
				if row is Dictionary and Review._number(row.get("rating")) and float(row["rating"])>=0.0:
					samples.append(float(row["rating"]))
	else:
		for row in s["history"]:
			if not row is Dictionary or not Review._number(row.get("rating")) or float(row["rating"])<0.0: continue
			var played_tier := str(row.get("tier",""))
			if played_tier.is_empty(): played_tier=str(terms(str(row.get("tag",""))).get("tier",""))
			if not bool(row.get("trial", false)) and played_tier==TIERS[tier-1]:
				samples.append(float(row["rating"]))
			if samples.size() >= 20:
				break
	var mean := 1.0
	if not samples.is_empty():
		mean = 0.0
		for value in samples:
			mean += value / float(samples.size())
	var spread := 0.0
	for value in samples:
		spread += absf(value - mean) / float(samples.size())
	var skill := float(c["skill"])
	var elo_target := float(GameData.scene_rosters()[tier]["threshold"])
	var exposure: int = int(Accounts.value(c,"main","matches",0)) if tier == 0 else int(s["appearances"].get(TIERS[tier-1], 0))
	var elo:=int(Accounts.value(c,"main","elo",0))
	var factors := {
		"ELO": clampf(float(elo) / elo_target * 75.0, 0.0, 100.0),
		"FORM": clampf(mean * 65.0, 0.0, 100.0),
		"CONSISTENCY": clampf(float(dev["consistency"]) * 0.5 + (100.0 - spread * 180.0) * 0.5, 0.0, 100.0),
		"ROLE": Roles.skill(role, str(role["preferred_role"])),
		"POTENTIAL": float(dev["potential"]),
		"CHARACTER": float(s["professionalism"]),
		"TOURNAMENTS": minf(100.0, 35.0 + 8.0 * float(s["tournament_maps"]) + 15.0 * float(c.get("tournaments", {}).get("player_titles", 0)) + 12.0 * float(s["amateur"].get("titles", 0))),
		"EXPERIENCE": minf(100.0, float(exposure) / float(MIN_MATCHES[tier]) * 85.0)
	}
	factors["RESPECT"] = Respect.score(c)
	var score := 0.0
	var weights := {"ELO":0.11,"FORM":0.18,"CONSISTENCY":0.10,"ROLE":0.15,"POTENTIAL":0.07,"CHARACTER":0.09,"TOURNAMENTS":0.09,"EXPERIENCE":0.11,"RESPECT":0.10}
	for key in factors:
		score += float(factors[key]) * float(weights[key])
	# Respect can only help an otherwise qualified player; do not make
	# first-team access harder merely because a rookie has no fame yet.
	var minimum: float = [60.0, 67.0, 74.0][tier]
	score = clampf((score-float(factors["RESPECT"])*0.10)/0.90 + float(factors["RESPECT"])*0.085,0.0,100.0)
	# ELO still contributes to the weighted assessment and to the club's
	# comparison of candidates. A seasonal reset is never a veto by itself.
	var required_elo := 0 # Compatibility field for older consumers.
	var required_maps := 8 if tier==0 else (18 if tier==1 else 25)
	var required_skill := float(MIN_SKILL[tier])-10.0 if tier==0 else (65.0 if tier==1 else 80.0)
	var recent_ok := tier==0 or (samples.size()>=8 and mean>=1.0)
	var hard_gates := exposure>=required_maps and skill>=required_skill and recent_ok
	return {"score":score,"minimum":minimum,"factors":factors,"eligible":hard_gates and score>=minimum,"samples":samples.size(),"hard_gates":hard_gates,"required_elo":required_elo,"required_maps":required_maps,"required_skill":required_skill,"recent_rating":mean,"recent_ok":recent_ok,"actual_elo":elo,"actual_maps":exposure,"actual_skill":skill}

static func eligible(c: Dictionary, tier: int) -> bool:
	return bool(assessment(c, tier)["eligible"])

static func stage(c: Dictionary) -> int:
	var s := state(c)
	var highest := int(s["highest_tier"])
	for i in range(TIERS.size()):
		if int(s["appearances"].get(TIERS[i],0)) > 0:
			highest = maxi(highest,i)
	var deal: Dictionary = s["contract"]
	if not deal.is_empty():
		highest = maxi(highest, TIERS.find(deal["tier"]))
	if highest >= 2 and int(s["t1_titles"]) >= 3 and int(s["appearances"]["T1"]) >= 60 and float(s["reputation"]) >= 80.0:
		return 6
	if highest >= 0:
		return highest + 3
	if not s["amateur"].is_empty():
		return 2
	if int(Accounts.primary(c, "matches", 0)) >= 10 and (int(Accounts.primary(c, "elo", 650)) >= 1100 or float(c["skill"]) >= 48.0):
		return 1
	return 0

# No career means historical fallback for old match rows without a tier.
static func terms(tag: String,c: Dictionary={}) -> Dictionary:
	return ContractData._terms(tag,c)

const ProGame = preload("res://scripts/pro_game_skill.gd")
