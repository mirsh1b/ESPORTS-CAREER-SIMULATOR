extends RefCounted
## One career command and, for matches, the state needed to finish it.
## The scene owns the clock, presentation and save requests.

const DynamicCareer = preload("res://scripts/dynamic_career.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const ProCareer = preload("res://scripts/pro_career.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

enum Outcome { BLOCKED, LINK_REQUIRED, TEAM_UNAVAILABLE, SAVE, NO_LINEUP, AMATEUR, LIVE }
enum Intermission { NONE, HALFTIME, OVERTIME }

var session: Dictionary = {}
var kind: String
var duration: int
var participants: Array = []
var _career: Dictionary
var _start: String
var _deal: Dictionary = {}
var _format: int
var _half: int


func execute(career: Dictionary, action: String, tag: String) -> Outcome:
	_career = career
	if action in ["sign", "official", "renew", "loan"] and not ProCareer.profile_link_ready(career):
		return Outcome.LINK_REQUIRED
	match action:
		"scrim":
			kind = "TEAM SCRIM"
			if not load("res://scripts/team_scrims.gd").reason(career).is_empty() or not Calendar.begin(career,kind):
				return Outcome.BLOCKED
			_start = Calendar.stamp(career)
			session = load("res://scripts/team_scrims.gd").prepare(career,tag)
			if session.is_empty():
				Calendar.cancel_match_start(career)
				return Outcome.NO_LINEUP
			_deal = {"tag":session.tag}
			_format = MatchFormat.version_of(session.simulator.result)
			_half = MatchFormat.half(_format)
			return Outcome.LIVE
		"trial_match", "official":
			return _begin_live(action == "trial_match")
		"amateur_map":
			return _begin_amateur()
		"amateur_create":
			if not ProCareer.create_amateur(career, tag):
				return Outcome.TEAM_UNAVAILABLE
		"dynamic_goal":
			DynamicCareer.choose_goal(career, tag)
		"transfer_request":
			DynamicCareer.request_transfer(career)
		"transfer_withdraw":
			DynamicCareer.withdraw_request(career)
		"trial":
			ProCareer.start_trial(career, tag)
		"sign":
			ProCareer.sign(career, tag)
		"coach_support":
			ProCareer.coach_talk(career,true)
		"coach_conflict":
			ProCareer.coach_talk(career,false)
		"loan":
			ProCareer.loan(career,tag)
		"negotiate_salary":
			ProCareer.negotiate(career,tag,115,100)
		"negotiate_bonus":
			ProCareer.negotiate(career,tag,100,125)
		"decline":
			ProCareer.decline(career)
		"renew":
			ProCareer.renew(career)
	return Outcome.SAVE


func _begin_amateur() -> Outcome:
	var amateur: Dictionary = ContractData.state(_career)["amateur"]
	if not ProCareer.AmateurRoster.match_reason(_career).is_empty() or int(_career["day"]) < int(amateur["next_day"]):
		return Outcome.BLOCKED
	if not Calendar.begin(_career, "OFFICIAL"):
		return Outcome.BLOCKED
	kind = "AMATEUR CUP"
	_start = Calendar.stamp(_career)
	if not ProCareer.amateur_match(_career, -1, true):
		return _no_lineup()
	duration = int(ContractData.state(_career).get("last_manual_duration", 60))
	return Outcome.AMATEUR


func _begin_live(trial: bool) -> Outcome:
	var state := ContractData.state(_career)
	_deal = state["trial"] if trial else state["contract"]
	if _deal.is_empty() or (trial and bool(_deal.get("offer", false))) or (not trial and int(state["bench_since"]) > 0):
		return Outcome.BLOCKED
	kind = "TRIAL" if trial else "OFFICIAL"
	if not Calendar.begin(_career, kind):
		return Outcome.BLOCKED
	_start = Calendar.stamp(_career)
	session = ProCareer.prepare_live(_career, trial, -1, true)
	if session.is_empty():
		return _no_lineup()
	_format = MatchFormat.version_of(session["simulator"].result)
	_half = MatchFormat.half(_format)
	return Outcome.LIVE


func _no_lineup() -> Outcome:
	Calendar.cancel_match_start(_career)
	ProCareer.note(_career, "No available lineup at this time. Try again later.")
	return Outcome.NO_LINEUP


func finished() -> bool:
	return bool(session["simulator"].finished)


func completed_rounds() -> int:
	return session["simulator"].result.get("rounds", []).size()


func intermission(completed: int) -> Intermission:
	if completed == _half: return Intermission.HALFTIME
	if MatchFormat.overtime_reset(completed, _format): return Intermission.OVERTIME
	return Intermission.NONE


func play_round() -> void:
	session["simulator"].play_round()


func settle_live() -> bool:
	if kind=="TEAM SCRIM":
		if session.get("_settled",false): return false
		if not load("res://scripts/team_scrims.gd").finish(_career,session):
			Calendar.cancel_match_start(_career)
			return false
		duration=session.duration
		participants=session.participant_ids
		return true
	if ProCareer.finish_live(_career, session, false):
		duration = int(ProCareer.state(_career).get("last_manual_duration", 60))
		participants = session.get("participant_ids", [])
		return true
	var rejected: Array = _career["recovery_pro_results"] if _career.get("recovery_pro_results") is Array else []
	rejected.append({
		"day": int(_career.get("day", 1)), "tag": str(session.get("tag", "")),
		"trial": bool(session.get("trial_match", false)),
		"result": session["simulator"].result.duplicate(true), "reason": "PRO_SETTLEMENT_REJECTED",
	})
	_career["recovery_pro_results"] = rejected
	Calendar.cancel_match_start(_career)
	ProCareer.note(_career, "Матч не засчитан. Результат оставлен в памяти для диагностики.")
	return false


func record_elapsed() -> void:
	Calendar.record(_career, kind, _start, str(_deal.get("tag", "")))
