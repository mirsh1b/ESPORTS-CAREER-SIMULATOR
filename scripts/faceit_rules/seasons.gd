extends "res://scripts/faceit_rules/common.gd"

# The calendar, not the active FACEIT account, owns the season clock.
static func season_period(day: int) -> int:
	return floori(float(maxi(1, day) - 1) / SEASON_DAYS) + 1

static func season_number(career: Dictionary) -> int:
	return season_period(int(career.get("day", 1))) + int(career.get("faceit_season_clock", {}).get("offset", 0))

static func season_days_left(career: Dictionary) -> int:
	return SEASON_DAYS - (maxi(1, int(career.get("day", 1))) - 1) % SEASON_DAYS

static func reset_elo(elo: int) -> int:
	return mini(elo, SEASON_RESET_THRESHOLD)

static func _season_baseline(career: Dictionary, accounts: Dictionary) -> Dictionary:
	var baseline := {}
	for p in career.get("faceit_players", []):
		if bool(p.get("faceit_no_account",false)): continue
		baseline[p["id"]] = int(p["elo"])
	for p in accounts["npc"].values():
		baseline[p["id"]] = int(p["elo"])
	return baseline

static func _season_account(data: Dictionary, number: int, baseline: Dictionary, archive: Array, last_reset: int = 0) -> void:
	data["faceit_season"] = {"number": number, "own_start": int(data.get("elo", 650)), "npc_start": baseline.duplicate(), "matches_start": int(data.get("matches", 0)), "wins_start": int(data.get("wins", 0)), "archive": archive, "last_reset": last_reset}

static func _repair_season(data: Dictionary, number: int, baseline: Dictionary) -> void:
	var s: Dictionary = data.get("faceit_season", {}) if data.get("faceit_season", {}) is Dictionary else {}
	var defaults := {"number": number, "own_start": int(data.get("elo", 650)), "npc_start": baseline.duplicate(), "matches_start": int(data.get("matches", 0)), "wins_start": int(data.get("wins", 0)), "archive": [], "last_reset": 0}
	for key in defaults:
		var fallback = defaults[key]
		var value = s.get(key)
		if not s.has(key) or (not (value is int or value is float) if fallback is int or fallback is float else typeof(value) != typeof(fallback)):
			s[key] = fallback
	data["faceit_season"] = s

static func _archive_season(data: Dictionary, end_ratings: Dictionary, next_elo: int) -> Array:
	var s: Dictionary = data.get("faceit_season", {}) if data.get("faceit_season", {}) is Dictionary else {}
	var archive: Array = Schema.dictionary_rows(s.get("archive", []))
	if int(s.get("number", 0)) <= 0:
		return archive
	var elo := int(data.get("elo", 650))
	var own_delta := elo - int(s.get("own_start", elo))
	var old_base: Dictionary = s.get("npc_start", {}) if s.get("npc_start", {}) is Dictionary else {}
	var rank := 1
	for id in end_ratings:
		if int(end_ratings[id]) - int(old_base.get(id, end_ratings[id])) > own_delta:
			rank += 1
	var played := maxi(0, int(data.get("matches", 0)) - int(s.get("matches_start", data.get("matches", 0))))
	var prize := season_reward(played, rank, elo)
	if prize != "NO REWARD":
		var social_data: Dictionary = data.get("faceit_social", {})
		var titles: Dictionary = social_data.get("season_titles", {})
		titles[str(s["number"])] = prize
		social_data["season_titles"] = titles
		data["faceit_social"] = social_data
	archive.append({"number": s["number"], "elo": elo, "delta": own_delta, "matches": played, "rank": rank, "reward": prize, "reset_elo": next_elo, "reset_loss": elo - next_elo})
	while archive.size() > 40:
		archive.pop_front()
	return archive

static func sync_season(career: Dictionary) -> Dictionary:
	var accounts := Accounts.state(career)
	var period := season_period(int(career.get("day", 1)))
	var clock: Dictionary = career.get("faceit_season_clock", {}) if career.get("faceit_season_clock", {}) is Dictionary else {}
	var own: Array = [career]
	for id in accounts["own"]:
		if str(id) != str(accounts["active"]):
			own.append(accounts["own"][id]["data"])
	if not (clock.get("period") is int or clock.get("period") is float) or not (clock.get("offset") is int or clock.get("offset") is float):
		# Migrate legacy 90-day seasons without losing Elo, titles, or unfinished progress.
		var old_number := 0
		for data in own:
			var old_season: Dictionary = data.get("faceit_season", {}) if data.get("faceit_season", {}) is Dictionary else {}
			old_number = maxi(old_number, int(old_season.get("number", 0)))
		clock = {"period": period, "offset": maxi(0, old_number - period), "npc_removed": 0, "resets": 0}
		career["faceit_season_clock"] = clock
		var number := season_number(career)
		var baseline := _season_baseline(career, accounts)
		for data in own:
			var old_season: Dictionary = data.get("faceit_season", {}) if data.get("faceit_season", {}) is Dictionary else {}
			if old_season.is_empty():
				_season_account(data, number, baseline, [])
			else:
				old_season["number"] = number
				old_season["last_reset"] = 0
				_repair_season(data, number, baseline)
				var sd: Dictionary = data.get("faceit_social", {})
				var q: Dictionary = sd.get("qualification", {})
				if not q.is_empty():
					q["season"] = number
		SeasonAwards.begin(career, number)
		return career["faceit_season"]
	var current := season_number(career)
	if period > int(clock["period"]):
		var previous_period := int(clock["period"])
		var previous_number := previous_period + int(clock["offset"])
		SeasonAwards.close(career, previous_number, previous_period * SEASON_DAYS, (previous_period - 1) * SEASON_DAYS + 1)
		var final_ratings := _season_baseline(career, accounts)
		var archives: Array = []
		var losses: Array = []
		for data in own:
			var elo := int(data.get("elo", 650))
			var next := reset_elo(elo)
			archives.append(_archive_season(data, final_ratings, next))
			losses.append(elo - next)
			data["elo"] = next
			var sd: Dictionary = data.get("faceit_social", {})
			var q: Dictionary = sd.get("qualification", {})
			if q.get("status", "") == "ACTIVE":
				q["status"] = "EXPIRED"
		var removed := 0
		for p in career.get("faceit_players", []):
			if bool(p.get("faceit_no_account",false)): continue
			var old_elo := int(p["elo"])
			p["elo"] = reset_elo(old_elo)
			removed += old_elo - int(p["elo"])
		for p in accounts["npc"].values():
			var old_elo := int(p["elo"])
			p["elo"] = reset_elo(old_elo)
			removed += old_elo - int(p["elo"])
		clock["npc_removed"] = int(clock.get("npc_removed", 0)) + removed
		clock["resets"] = int(clock.get("resets", 0)) + 1
		clock["period"] = period
		var baseline := _season_baseline(career, accounts)
		for i in range(own.size()):
			_season_account(own[i], current, baseline, archives[i], int(losses[i]))
	else:
		# Account created mid-season; NPCs must never reset again on account switch.
		var s: Dictionary = career.get("faceit_season", {}) if career.get("faceit_season", {}) is Dictionary else {}
		if s.is_empty() or int(s.get("number", 0)) != current:
			var archive: Array = s.get("archive", []) if s.get("archive", []) is Array else []
			_season_account(career, current, _season_baseline(career, accounts), archive)
		elif not s.get("npc_start") is Dictionary or not s.get("archive") is Array or not (s.get("own_start") is int or s.get("own_start") is float) or not (s.get("matches_start") is int or s.get("matches_start") is float) or not (s.get("wins_start") is int or s.get("wins_start") is float) or not (s.get("last_reset") is int or s.get("last_reset") is float):
			_repair_season(career, current, _season_baseline(career, accounts))
	SeasonAwards.begin(career, current)
	return career["faceit_season"]

static func season_gain(career: Dictionary, profile: Dictionary) -> int:
	var s: Dictionary = career.get("faceit_season", {})
	if profile["id"] == "you":
		return int(profile["elo"]) - int(s.get("own_start", profile["elo"]))
	return int(profile["elo"]) - int(s.get("npc_start", {}).get(profile["id"], profile["elo"]))
