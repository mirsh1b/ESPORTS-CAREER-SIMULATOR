extends RefCounted
const PersonalNewsData = preload("res://scripts/personal_news_data.gd")
const Memories = preload("res://scripts/career_memories.gd")
const MuseumAccounts = preload("res://scripts/faceit_accounts.gd")
const Respect = preload("res://scripts/player_respect.gd")

const DynamicCareer = preload("res://scripts/dynamic_career.gd")

const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const DMProgress = preload("res://scripts/dm_progress.gd")
const DMCoach = preload("res://scripts/dm_career.gd")

const FaceitWorld = preload("res://scripts/faceit_world.gd")
const CareerStats = preload("res://scripts/career_stats.gd")
const ProCareer = preload("res://scripts/pro_career.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const Roles = preload("res://scripts/role_system.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const RankedPsychology = preload("res://scripts/npc_parties.gd")
const Special = preload("res://scripts/special_npc.gd")


# Called only by the match room after claiming the completion.
# Report a precise rejection without weakening the account-identity guard.
static func faceit_rejection_reason(career: Dictionary, pending_lobby: Dictionary, result: Dictionary) -> String:
	if not str(result.get("profile_match_id","")).is_empty(): return "ALREADY_ARCHIVED"
	var board: Variant=result.get("scoreboard")
	var rounds: Variant=result.get("rounds")
	if not board is Array or board.is_empty() or not board[0] is Dictionary or board[0].get("id")!="you" or not board[0].get("role") is String or not rounds is Array or rounds.is_empty(): return "INVALID_SCOREBOARD_OR_ROUNDS"
	for field in ["our_score","enemy_score","elo_delta","player_rating"]:
		var value: Variant=result.get(field)
		if not (value is int or value is float) or not is_finite(float(value)): return "INVALID_FIELD:" + field
	if not result.get("won") is bool or not result.get("map") is String or not result.get("opponent") is String: return "INVALID_RESULT"
	if not FaceitWorld.ranked_result_matches_lobby(pending_lobby,result): return "INCOMPLETE_OR_FOREIGN_RESULT"
	if not MuseumAccounts.matches_session(career,pending_lobby): return "PLAYER_ACCOUNT_CHANGED"
	var mismatch := FaceitWorld.npc_session_mismatch(career,pending_lobby)
	if not mismatch.is_empty(): return "NPC_ACCOUNT_CHANGED:" + mismatch
	return ""

static func _preserve_faceit_rejection(career: Dictionary,result: Dictionary,rejection: String) -> void:
	push_warning("FACEIT settlement rejected: " + rejection)
	if rejection=="ALREADY_ARCHIVED": return
	var recovery: Array = career.get("recovery_faceit_results",[]) if career.get("recovery_faceit_results",[]) is Array else []
	var record := result.duplicate(true)
	record["_settlement_error"] = rejection
	record["_settlement_day"] = int(career.get("day",1))
	record["_settlement_minute"] = int(career.get("calendar",{}).get("minute",0))
	recovery.append(record)
	career["recovery_faceit_results"]=recovery

static func apply_faceit_result(career: Dictionary, pending_lobby: Dictionary, result: Dictionary) -> bool:
	var rejection := faceit_rejection_reason(career,pending_lobby,result)
	if not rejection.is_empty():
		_preserve_faceit_rejection(career,result,rejection)
		return false
	var board: Array = result["scoreboard"]
	FaceitRules.sync_season(career)
	# Commit the real archive before awarding player counters. The world
	# settlement returns false without mutating match counters on rejection.
	if not FaceitWorld.apply_match(career,pending_lobby,result,false):
		_preserve_faceit_rejection(career,result,"ARCHIVE_OR_SETTLEMENT_REJECTED")
		return false
	Form.clear_dm_warmup(career)
	career["matches"] = int(career.get("matches", 0)) + 1
	if bool(result["won"]):
		career["wins"] = int(career.get("wins", 0)) + 1
		career["streak"] = maxi(0, int(career.get("streak", 0))) + 1
	else:
		career["losses"] = int(career.get("losses", 0)) + 1
		career["streak"] = mini(0, int(career.get("streak", 0)) - 1)

	# Publish a Papich reaction from the actual settled NPC history before the
	# news snapshot is captured. The daily feed still owns cooldown/queue rules.
	var special_griefed := false
	for row in board:
		if row is Dictionary and str(row.get("id",""))==Special.ID and not str(row.get("griefed_by","")).is_empty():
			special_griefed=true
			break
	if special_griefed:
		for raw in career.get("faceit_players",[]):
			if raw is Dictionary and Special.is_identity(str(raw.get("id",""))):
				Special.daily_post(raw,int(career.get("day",1)))
				break
	var personal: Dictionary = result["scoreboard"][0]
	var role_data := Roles.player_data(career)
	Roles.experience(role_data, str(personal["role"]), 0.45 if bool(result["won"]) else 0.30)
	var previous_elo := int(career.get("elo", 650))
	career["elo"] = maxi(400, previous_elo + int(result["elo_delta"]))
	result["elo_delta"] = int(career["elo"]) - previous_elo
	if int(career["elo"])>maxi(previous_elo,int(career.get("peak_elo",650))) and MuseumAccounts.active_id(career)=="main":
		DynamicCareer.ControllerRules.milestone(career,"PEAK",int(career["day"]))
		career["peak_elo"]=career["elo"]
	if str(career.get("darknet_service",{}).get("active",{}).get("slot",""))!=MuseumAccounts.active_id(career):
		FaceitWorld.MonthlyLadder.record(career,career,"you",bool(result["won"]),int(career["day"]),str(result.get("profile_match_id","")))
	var archived: Dictionary=result.get("player_stats",{}).get("you",{})
	if not archived.is_empty():
		if not archived.has("elo_before"): archived["elo_before"]=previous_elo
		archived["elo_after"]=int(career["elo"])
		archived["elo_delta_actual"]=int(result["elo_delta"])
		FaceitWorld.MatchArchive.record_elo(career,str(result.get("profile_match_id","")),archived)
	DMProgress.record_faceit(career,result)
	var coach_entry := personal.duplicate()
	coach_entry["rating"]=float(result["player_rating"])
	coach_entry["won"]=bool(result["won"])
	coach_entry["profile_match_id"]=str(result.get("profile_match_id",""))
	DMCoach.observe(career,coach_entry,int(career.get("day",1)))
	Attributes.practice(career, str(result["map"]), str(personal["role"]), float(result["player_rating"]), false, "FACEIT", result["rounds"].size())
	Form.update(career,"MATCH",int(career["day"]),float(result["player_rating"]),bool(result["won"]),result["rounds"].size())
	RankedPsychology.record_ranked(career,1 if bool(result["won"]) else -1,int(career["day"]))

	var history: Array = career.get("history", [])
	history.append({
		"won": bool(result["won"]),
		"score": "%d-%d" % [int(result["our_score"]), int(result["enemy_score"])],
		"opponent": str(result["opponent"]),
		"elo_delta": int(result["elo_delta"])
	})
	while history.size() > 20:
		history.pop_front()
	career["history"] = history
	Respect.refresh_ladder(career)
	FaceitRules.after_match(career, result)
	Moderation.record_player_loss(career, pending_lobby, result)
	Moderation.observe_result(career, result)
	career["last_match"] = result
	CareerStats.record(career, result)
	if MuseumAccounts.active_id(career) == "main":
		Memories.match_result(career,result,"FACEIT")
	DynamicCareer.match_result(career, "FACEIT", float(result["player_rating"]), bool(result["won"]))
	ProCareer.tick(career, 8 if float(result["player_rating"]) >= 1.05 else 0)
	FaceitRules.sync_season(career)
	if not career.get("darknet_service",{}).get("active",{}).is_empty():
		var service=load("res://scripts/darknet_service.gd")
		service.record_match(career,result)
	PersonalNewsData.capture(career)
	return true

# Shared permanent training settlement for manual and scheduled activities.
static func apply_training(career: Dictionary, category: String) -> void:
	if not Attributes.FOCUS.has(category) or Attributes.remaining_practice(career) <= 0.00001:
		return
	var factor := DynamicCareer.training_factor(career)
	Attributes.train(career,category,factor)
	Form.update(career,"TRAIN",int(career["day"]))
	var role_data := Roles.player_data(career)
	var trained: Array = {"AIM":["ENTRY","AWP"],"UTILITY":["SUPPORT","RIFLER"],"GAME SENSE":["IGL","RIFLER"],"MOVEMENT":["ENTRY","RIFLER"],"CLUTCH":["RIFLER","AWP"],"TEAM PLAY":["SUPPORT","IGL"]}.get(category,[])
	for role in trained:
		Roles.train(role_data,role,0.45 * Attributes.practice_quality(career) * factor)
	ProCareer.tick(career,6)
	DynamicCareer.activity(career,"TRAINING")
