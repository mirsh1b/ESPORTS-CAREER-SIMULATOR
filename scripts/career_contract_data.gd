extends RefCounted

const GameData = preload("res://scripts/game_data.gd")
const TIERS = ["T3", "T2", "T1"]
const SALARY = [140, 700, 2100]
const TERM = [56, 84, 112]

# Persistent professional data is deliberately independent of the match engine.
static func fresh() -> Dictionary:
	return {"balance": 0, "earned": 0, "contract": {}, "invitations": [], "trial": {}, "next_scout": 1, "paid_through": 1, "confidence": 60, "bench_since": 0, "appearances": {"T3": 0, "T2": 0, "T1": 0}, "wins": 0, "matches": 0, "rating_sum": 0.0, "history": [], "events": [], "offers": [], "loan": {}, "amateur": {}, "reputation": 0.0, "professionalism": 65.0, "coach_relation": 65, "win_bonuses": 0, "tournament_maps": 0, "highest_tier": -1, "last_coach_day": -1, "last_loan_day": -100, "transfer_fees": 0, "best_rating": 0.0, "t1_titles": 0, "transfer_history": []}

static func state(c: Dictionary) -> Dictionary:
	if not c.get("pro_career", {}) is Dictionary:
		c["pro_career"] = {}
	var s: Dictionary = c.get("pro_career", {})
	var defaults := fresh()
	for key in defaults:
		if not s.has(key) or not _compatible(s[key], defaults[key]):
			s[key] = defaults[key]
	for tier in TIERS:
		if not s["appearances"].has(tier):
			s["appearances"][tier] = 0
	# Old contracts lacked fields that newer scouting/finance views require.
	var deal: Dictionary = s["contract"]
	if not deal.is_empty():
		var base: Dictionary = _terms(str(deal.get("tag", "")),c)
		if not base.is_empty():
			for key in base:
				if not deal.has(key):
					deal[key] = base[key]
			if not deal.has("start"):
				deal["start"] = int(c.get("day", 1))
			if not deal.has("end"):
				deal["end"] = int(deal["start"]) + int(deal["duration"])
			if not deal.has("win_bonus"):
				deal["win_bonus"] = 0
		else:
			# Retain a legacy contract with an unknown club for inspection.
			if not deal.has("tier"):
				deal["tier"] = "T3"
			if not deal.has("tag"):
				deal["tag"] = "LEGACY"
			for key in ["daily", "buyout", "win_bonus"]:
				if not deal.has(key):
					deal[key] = 0
			if not deal.has("start"):
				deal["start"] = int(c.get("day", 1))
			if not deal.has("duration"):
				deal["duration"] = 56
			if not deal.has("end"):
				deal["end"] = int(deal["start"]) + int(deal["duration"])
	c["pro_career"] = s
	return s


static func _compatible(value: Variant, fallback: Variant) -> bool:
	if fallback is int or fallback is float:
		return (value is int or value is float) and is_finite(float(value))
	return typeof(value) == typeof(fallback)

static func status(c: Dictionary) -> String:
	var s := state(c)
	var contract: Dictionary = s["contract"]
	if contract.is_empty():
		return "FREE AGENT"
	return "%s / %s" % [contract["tag"], "BENCHED" if int(s["bench_since"]) > 0 else "STARTER"]

static func _terms(tag: String,c: Dictionary={}) -> Dictionary:
	var club := GameData.scene_club(tag,c)
	var tier := TIERS.find(club.get("tier",""))
	if tier<0: return {}
	return {"tag": tag, "tier": TIERS[tier], "daily": int(SALARY[tier]) / 7, "duration": TERM[tier], "buyout": int(SALARY[tier]) * 8}
