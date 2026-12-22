extends "res://scripts/faceit_rules/common.gd"

const Seasons = preload("res://scripts/faceit_rules/seasons.gd")
const Social = preload("res://scripts/faceit_rules/social.gd")

static func community_for(id: String) -> String:
	return COMMUNITIES[absi(id.hash()) % COMMUNITIES.size()]

static func join_community(career: Dictionary, name: String) -> bool:
	if not name.is_empty() and not name in COMMUNITIES:
		return false
	if Social.social(career)["qualification"].get("status", "") == "ACTIVE" and name != Social.social(career)["community"]:
		return false
	Social.social(career)["community"] = name
	return true

static func start_qualification(career: Dictionary) -> bool:
	var s := Social.social(career)
	var q: Dictionary = s["qualification"]
	if str(s["community"]).is_empty() or int(career["elo"]) < 1400 or int(career["matches"]) < 15:
		return false
	if q.get("status", "") == "ACTIVE" or int(q.get("season", 0)) == Seasons.season_number(career):
		return false
	s["qualification"] = {"status": "ACTIVE", "season": Seasons.season_number(career), "played": 0, "wins": 0, "identity_version":1}
	QualificationIdentity.begin(career,"you",QualificationIdentity.active_uid(career),Seasons.season_number(career),int(career["day"]))
	return true

static func advance_qualification(career: Dictionary, won: bool,result: Dictionary={}) -> void:
	var s := Social.social(career)
	var q: Dictionary = s["qualification"]
	if q.get("status", "") != "ACTIVE":
		return
	var uid := QualificationIdentity.active_uid(career)
	var lobby: Dictionary=result.get("lobby",{})
	var stamp: Dictionary=lobby.get("_identity_at_start",{}).get("you",{})
	QualificationIdentity.observe(career,q,"you",uid,stamp,int(career["day"]))
	q["played"] = int(q["played"]) + 1
	q["wins"] = int(q["wins"]) + int(won)
	if int(q["played"]) >= 5:
		q["status"] = "QUALIFIED" if int(q["wins"]) >= 3 else "FAILED"
		if q["status"] == "QUALIFIED":
			s["qualification_titles"] = int(s["qualification_titles"]) + 1
			q["scouting_until"] = int(career["day"]) + 30 if not q.has("identity_version") else 0
		if q.has("identity_version"): QualificationIdentity.finish(career,q,"you",uid,int(career["day"]))
