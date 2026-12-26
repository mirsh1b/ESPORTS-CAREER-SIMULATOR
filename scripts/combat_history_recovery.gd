extends RefCounted

const MatchFormat = preload("res://scripts/match_score_rules.gd")
const StatRepair = preload("res://scripts/combat_stat_reconciliation.gd")
const CareerStats = preload("res://scripts/career_stats.gd")
const ProfileArchive = preload("res://scripts/profile_match_archive.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")

const RestoreChecks=preload("res://scripts/career_restore_checks.gd")
const VERSION := RestoreChecks.COMBAT_VERSION
const DAMAGE_PER_KILL := 100
const EXTREME_ROUND_LIMIT := 204
const HISTORY_KEYS := ["history", "faceit_history", "match_archive"]

# The bad combat build emitted non-lethal hit/miss events and accumulated
# damage beyond the damage budget of its kills. Fixed lethal builds now stamp
# flow version 3, so future combat changes are not guessed from old statistics.
static func migrate(career: Dictionary) -> Dictionary:
	if not RestoreChecks.needs_combat_history(career):
		return {"changed": false, "matches": 0, "elo_reverted": 0, "records": 0}

	var cards: Dictionary = {}
	var raw_archive: Variant = career.get("profile_match_archive", {})
	if raw_archive is Dictionary:
		var raw_maps: Variant = raw_archive.get("maps", {})
		if raw_maps is Dictionary:
			cards = raw_maps

	var bad_ids: Dictionary = {}
	# Account payloads can point back to their owning profile. Traverse each
	# Dictionary identity once so recovery remains cycle-safe on real saves.
	var scanned_records: Array = []
	for raw_id in cards.keys():
		var match_id := str(raw_id)
		if _bad_card(cards[raw_id]):
			bad_ids[match_id] = true

	_collect_bad_from_record(career, bad_ids, cards, scanned_records)

	var raw_players: Variant = career.get("faceit_players", [])
	if raw_players is Array:
		for player in raw_players:
			if player is Dictionary:
				_collect_bad_from_record(player, bad_ids, cards, scanned_records)

	var accounts: Dictionary = career.get("faceit_accounts", {}) if career.get("faceit_accounts", {}) is Dictionary else {}
	var own: Dictionary = accounts.get("own", {}) if accounts.get("own", {}) is Dictionary else {}
	var active_id := str(accounts.get("active", "main"))
	if active_id.is_empty() and not own.is_empty():
		active_id = str(own.keys()[0])
	for account_id in own.keys():
		if str(account_id) == active_id:
			continue
		var account: Variant = own[account_id]
		if account is Dictionary:
			var data: Variant = account.get("data", {})
			if data is Dictionary:
				_collect_bad_from_record(data, bad_ids, cards, scanned_records)

	var npc_accounts: Variant = accounts.get("npc", {})
	if npc_accounts is Dictionary:
		for profile in npc_accounts.values():
			if profile is Dictionary:
				_collect_bad_from_record(profile, bad_ids, cards, scanned_records)

	var generations: Dictionary = career.get("npc_generations", {}) if career.get("npc_generations", {}) is Dictionary else {}
	for bucket_name in ["retired", "retired_aliases"]:
		var bucket: Variant = generations.get(bucket_name, {})
		if bucket is Dictionary:
			for profile in bucket.values():
				if profile is Dictionary:
					_collect_bad_from_record(profile, bad_ids, cards, scanned_records)

	var report := {"matches": 0, "elo_reverted": 0, "records": 0}
	if not bad_ids.is_empty():
		var day := maxi(1, int(career.get("day", 1)))
		var season_offset := int(career.get("faceit_season_clock", {}).get("offset", 0))
		_accumulate(report, _rollback_record(career, bad_ids, cards, "you", day, season_offset))

		if raw_players is Array:
			for player in raw_players:
				if player is Dictionary:
					_accumulate(report, _rollback_record(player, bad_ids, cards, str(player.get("id", "")), day, season_offset))

		for account_id in own.keys():
			if str(account_id) == active_id:
				continue
			var account: Variant = own[account_id]
			if account is Dictionary and account.get("data") is Dictionary:
				_accumulate(report, _rollback_record(account["data"], bad_ids, cards, "you", day, season_offset))

		if npc_accounts is Dictionary:
			for profile_id in npc_accounts.keys():
				var profile: Variant = npc_accounts[profile_id]
				if profile is Dictionary:
					_accumulate(report, _rollback_record(profile, bad_ids, cards, str(profile_id), day, season_offset))

		for bucket_name in ["retired", "retired_aliases"]:
			var bucket: Variant = generations.get(bucket_name, {})
			if bucket is Dictionary:
				for profile_id in bucket.keys():
					var profile: Variant = bucket[profile_id]
					if profile is Dictionary:
						_accumulate(report, _rollback_record(profile, bad_ids, cards, str(profile.get("id", profile_id)), day, season_offset))

		_remove_match_references(career, bad_ids)
		if career.has("role_kd_daily") or career.has("role_kd_daily_version"):
			CareerStats._record_role_kd_daily(career, {})
		ProfileArchive.prune(career)

	career["combat_history_recovery_v1"] = VERSION
	career["combat_history_recovery"] = {
		"version": VERSION,
		"rolled_back_matches": int(report["matches"]),
		"updated_records": int(report["records"]),
		"elo_delta_reverted": int(report["elo_reverted"]),
		"day": maxi(1, int(career.get("day", 1)))
	}
	return {
		"changed": true,
		"matches": int(report["matches"]),
		"elo_reverted": int(report["elo_reverted"]),
		"records": int(report["records"])
	}


static func _accumulate(target: Dictionary, source: Dictionary) -> void:
	target["matches"] = int(target.get("matches", 0)) + int(source.get("matches", 0))
	target["elo_reverted"] = int(target.get("elo_reverted", 0)) + int(source.get("elo_reverted", 0))
	target["records"] = int(target.get("records", 0)) + int(source.get("records", 0))


static func _valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _round_count(card: Dictionary) -> int:
	var count := maxi(0, int(card.get("our_score", 0)) + int(card.get("enemy_score", 0)))
	var order: Variant = card.get("round_order", "")
	if order is String:
		count = maxi(count, order.length())
	return count


static func _bad_card(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var card: Dictionary = value
	if int(card.get("combat_flow_version", 2)) >= 3:
		return false
	if _round_count(card) > EXTREME_ROUND_LIMIT:
		return true

	var board: Variant = card.get("scoreboard", [])
	if not board is Array or board.size() != 10:
		return false
	var total_kills := 0.0
	var total_damage := 0.0
	for raw_row in board:
		if not raw_row is Dictionary:
			return false
		var row: Dictionary = raw_row
		if not _valid_number(row.get("kills")) or not _valid_number(row.get("damage")):
			return false
		total_kills += maxf(0.0, float(row["kills"]))
		total_damage += maxf(0.0, float(row["damage"]))
	return total_damage > total_kills * float(DAMAGE_PER_KILL) + 0.01


static func _entry_round_count(row: Dictionary) -> int:
	var rounds := maxi(0, int(row.get("rounds", 0)))
	var score := str(row.get("score", "")).replace("-", ":").split(":")
	if score.size() == 2 and score[0].is_valid_int() and score[1].is_valid_int():
		rounds = maxi(rounds, int(score[0]) + int(score[1]))
	return rounds


static func _bad_entry(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var row: Dictionary = value
	if int(row.get("combat_flow_version", 2)) >= 3:
		return false
	if _entry_round_count(row) > EXTREME_ROUND_LIMIT:
		return true
	if not _valid_number(row.get("damage")) or not _valid_number(row.get("kills")):
		return false
	var assists := maxf(0.0, float(row.get("assists", 0)))
	var budget := (maxf(0.0, float(row["kills"])) + assists) * float(DAMAGE_PER_KILL)
	return float(row["damage"]) > budget + 0.01


static func _bad_result(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var result: Dictionary = value
	if int(result.get("combat_flow_version", 2)) >= 3:
		return false
	var rounds: Variant = result.get("rounds", [])
	if not rounds is Array:
		return false
	for round_data in rounds:
		if not round_data is Dictionary:
			continue
		var events: Variant = round_data.get("events", [])
		if not events is Array:
			continue
		for event in events:
			if event is Dictionary and str(event.get("type", "")).to_lower() in ["hit", "miss"]:
				return true
	return false


static func _collect_bad_from_record(record: Dictionary, bad_ids: Dictionary, cards: Dictionary, visited: Array = []) -> void:
	for seen in visited:
		if is_same(record, seen):
			return
	visited.append(record)
	for key in HISTORY_KEYS:
		var rows: Variant = record.get(key, [])
		if not rows is Array:
			continue
		for row in rows:
			if not row is Dictionary:
				continue
			var match_id := str(row.get("profile_match_id", ""))
			if match_id.is_empty():
				continue
			var card: Variant = cards.get(match_id, {})
			# An explicitly stamped fixed-engine card is authoritative even when
			# its score/round count is unusual; do not infer corruption from it.
			if card is Dictionary and int(card.get("combat_flow_version", 0)) >= 3:
				continue
			if _bad_entry(row) or _bad_card(card):
				bad_ids[match_id] = true

	var payload: Variant = record.get("faceit_account_payload", {})
	# get() supplies a new empty dictionary when the key is absent. Recursing
	# into it would never terminate, even with identity-based cycle detection.
	if payload is Dictionary and not payload.is_empty():
		_collect_bad_from_record(payload, bad_ids, cards, visited)

	var last: Variant = record.get("last_match", {})
	if _bad_result(last):
		var last_id := str(last.get("profile_match_id", ""))
		if not last_id.is_empty():
			bad_ids[last_id] = true


static func _collect_record_rows(record: Dictionary, bad_ids: Dictionary, found: Dictionary) -> void:
	for key in HISTORY_KEYS:
		var rows: Variant = record.get(key, [])
		if not rows is Array:
			continue
		for row in rows:
			if not row is Dictionary:
				continue
			var match_id := str(row.get("profile_match_id", ""))
			if bad_ids.has(match_id):
				_keep_best_entry(found, match_id, row)

	var payload: Variant = record.get("faceit_account_payload", {})
	if payload is Dictionary:
		for key in HISTORY_KEYS:
			var rows: Variant = payload.get(key, [])
			if not rows is Array:
				continue
			for row in rows:
				if not row is Dictionary:
					continue
				var match_id := str(row.get("profile_match_id", ""))
				if bad_ids.has(match_id):
					_keep_best_entry(found, match_id, row)

	var last: Variant = record.get("last_match", {})
	if last is Dictionary:
		var last_id := str(last.get("profile_match_id", ""))
		if bad_ids.has(last_id):
			_keep_best_entry(found, last_id, last)


static func _keep_best_entry(found: Dictionary, match_id: String, row: Dictionary) -> void:
	if not found.has(match_id) or row.size() > found[match_id].size():
		found[match_id] = row.duplicate(true)


static func _card_participant(card: Dictionary, participant_id: String) -> Dictionary:
	var board: Variant = card.get("scoreboard", [])
	if not board is Array:
		return {}
	for raw_row in board:
		if raw_row is Dictionary and str(raw_row.get("id", "")) == participant_id:
			return raw_row
	return {}


static func _enrich_entry(source: Dictionary, card: Dictionary, participant_id: String) -> Dictionary:
	var entry := source.duplicate(true)
	var participant := _card_participant(card, participant_id)
	for key in ["kills", "deaths", "assists", "damage", "headshots", "multi", "kas", "rating", "role", "team", "elo_before", "elo_after", "elo_delta_actual", "rating_model_version"]:
		if not entry.has(key) and participant.has(key):
			entry[key] = participant[key]
	for key in ["map", "day", "overtime_rules_version", "rating_model_version"]:
		if not entry.has(key) and card.has(key):
			entry[key] = card[key]
	if not entry.has("side_stats") and card.get("side_stats") is Dictionary:
		entry["side_stats"]=StatRepair.for_team(card["side_stats"],int(participant.get("team",-1)))
	if not entry.has("rounds"):
		entry["rounds"] = _round_count(card)
	if not entry.has("score"):
		var our_score := int(card.get("our_score", 0))
		var enemy_score := int(card.get("enemy_score", 0))
		var team := int(participant.get("team", 0))
		entry["score"] = "%d:%d" % [our_score, enemy_score] if team == 0 else "%d:%d" % [enemy_score, our_score]
	if not entry.has("won"):
		var our_score := int(card.get("our_score", 0))
		var enemy_score := int(card.get("enemy_score", 0))
		var team := int(participant.get("team", 0))
		entry["won"] = our_score > enemy_score if team == 0 else enemy_score > our_score
	if not entry.has("elo_delta_actual"):
		entry["elo_delta_actual"] = int(entry.get("delta", 0))
	return entry


static func _elo_delta(entry: Dictionary) -> int:
	if _valid_number(entry.get("elo_delta_actual")):
		return int(entry["elo_delta_actual"])
	if _valid_number(entry.get("delta")):
		return int(entry["delta"])
	if _valid_number(entry.get("elo_before")) and _valid_number(entry.get("elo_after")):
		return int(entry["elo_after"]) - int(entry["elo_before"])
	return 0


static func _elo_survives_season_reset(record: Dictionary, entry: Dictionary, root_day: int, season_offset: int) -> bool:
	var season: Variant = record.get("faceit_season", {})
	if not season is Dictionary or season.is_empty():
		return true
	var match_day := maxi(1, int(entry.get("day", root_day)))
	var match_number := FaceitRules.season_period(match_day) + season_offset
	var current_number := int(season.get("number", FaceitRules.season_period(root_day) + season_offset))
	if match_number >= current_number:
		return true
	var cap := FaceitRules.reset_elo(1000000)
	if int(season.get("own_start", 0)) >= cap:
		return false
	var archive: Variant = season.get("archive", [])
	if archive is Array:
		for old_season in archive:
			if old_season is Dictionary and int(old_season.get("number", 0)) > match_number and int(old_season.get("number", 0)) < current_number and int(old_season.get("reset_elo", 0)) >= cap:
				return false
	return true


static func _adjust_season(record: Dictionary, entry: Dictionary, delta: int, root_day: int, season_offset: int) -> void:
	var season: Variant = record.get("faceit_season", {})
	if not season is Dictionary or season.is_empty():
		return
	var match_day := maxi(1, int(entry.get("day", root_day)))
	var match_number := FaceitRules.season_period(match_day) + season_offset
	var current_number := int(season.get("number", FaceitRules.season_period(root_day) + season_offset))
	if match_number >= current_number:
		return

	season["matches_start"] = maxi(0, int(season.get("matches_start", 0)) - 1)
	season["wins_start"] = maxi(0, int(season.get("wins_start", 0)) - int(bool(entry.get("won", false))))
	var archive: Variant = season.get("archive", [])
	if not archive is Array:
		return
	for i in range(archive.size()):
		if not archive[i] is Dictionary or int(archive[i].get("number", 0)) != match_number:
			continue
		var old: Dictionary = archive[i]
		old["matches"] = maxi(0, int(old.get("matches", 0)) - 1)
		old["elo"] = int(old.get("elo", 0)) - delta
		old["delta"] = int(old.get("delta", 0)) - delta
		var reset := FaceitRules.reset_elo(int(old["elo"]))
		old["reset_elo"] = reset
		old["reset_loss"] = int(old["elo"]) - reset
		old["reward"] = FaceitRules.season_reward(int(old["matches"]), int(old.get("rank", 0)), int(old["elo"]))
		archive[i] = old
		break


static func _normal_score(value: Variant) -> String:
	return str(value).replace(":", "-").strip_edges()


static func _summary_matches(summary: Dictionary, match_row: Dictionary) -> bool:
	var a_score := _normal_score(summary.get("score", ""))
	var b_score := _normal_score(match_row.get("score", ""))
	if a_score.is_empty() or b_score.is_empty() or a_score != b_score:
		return false
	var a_opponent := str(summary.get("opponent", "")).strip_edges().to_lower()
	var b_opponent := str(match_row.get("opponent", "")).strip_edges().to_lower()
	if not a_opponent.is_empty() and not b_opponent.is_empty() and a_opponent != b_opponent:
		return false
	var a_delta: Variant = summary.get("elo_delta", summary.get("delta"))
	var b_delta: Variant = match_row.get("elo_delta", match_row.get("delta"))
	if _valid_number(a_delta) and _valid_number(b_delta) and int(a_delta) != int(b_delta):
		return false
	return true


static func _filter_rows(raw: Variant, bad_ids: Dictionary, candidates: Array, allow_summary: bool, removed_indices: Dictionary) -> Array:
	var result: Array = []
	if not raw is Array:
		return result
	for i in range(raw.size() - 1, -1, -1):
		var item: Variant = raw[i]
		var remove := false
		if item is Dictionary:
			var match_id := str(item.get("profile_match_id", ""))
			remove = bad_ids.has(match_id)
			if not remove and allow_summary and match_id.is_empty():
				for j in range(candidates.size() - 1, -1, -1):
					if _summary_matches(item, candidates[j]):
						candidates.remove_at(j)
						remove = true
						break
		if remove:
			removed_indices[i] = true
		else:
			result.push_front(item)
	return result


static func _filter_id_rows(raw: Variant, bad_ids: Dictionary) -> Array:
	var result: Array = []
	if not raw is Array:
		return result
	for item in raw:
		if item is Dictionary and bad_ids.has(str(item.get("profile_match_id", ""))):
			continue
		result.append(item)
	return result


static func _streak_after(old_streak: int, old_history: Array, new_history: Array, removed_indices: Dictionary) -> int:
	if new_history.is_empty():
		return 0
	var last: Variant = new_history[new_history.size() - 1]
	if not last is Dictionary or not last.has("won"):
		return old_streak
	var won := bool(last["won"])
	var sign := 1 if won else -1
	var run := 0
	for i in range(new_history.size() - 1, -1, -1):
		var row: Variant = new_history[i]
		if not row is Dictionary or not row.has("won") or bool(row["won"]) != won:
			break
		run += 1
	if run < new_history.size():
		return sign * run
	var old_tail_start := old_history.size()
	if not old_history.is_empty():
		var old_last: Variant = old_history[old_history.size() - 1]
		if old_last is Dictionary and old_last.has("won"):
			var old_won := bool(old_last["won"])
			for i in range(old_history.size() - 1, -1, -1):
				var row: Variant = old_history[i]
				if not row is Dictionary or not row.has("won") or bool(row["won"]) != old_won:
					break
				old_tail_start = i
	var removed_tail := 0
	for index in removed_indices.keys():
		if int(index) >= old_tail_start:
			removed_tail += 1
	if (old_streak > 0) == won and old_streak != 0:
		return sign * maxi(run, absi(old_streak) - removed_tail)
	return sign * run


static func _entry_round_wins(entry: Dictionary) -> int:
	var score := str(entry.get("score", "")).replace("-", ":").split(":")
	if score.size() == 2 and score[0].is_valid_int() and score[1].is_valid_int():
		return maxi(0, int(score[0]))
	return 0


static func _subtract_bucket(bucket: Dictionary, entry: Dictionary, card: Dictionary, participant_id: String) -> void:
	var version := MatchFormat.version_of(entry)
	var rounds := maxi(0, int(entry.get("rounds", _round_count(card))))
	var kills := maxi(0, int(entry.get("kills", 0)))
	var deaths := maxi(0, int(entry.get("deaths", 0)))
	var assists := maxi(0, int(entry.get("assists", 0)))
	var damage := maxi(0, int(entry.get("damage", 0)))
	var headshots := maxi(0, int(entry.get("headshots", 0)))
	var multi := maxi(0, int(entry.get("multi", 0)))
	var kas := maxi(0, int(entry.get("kas", 0)))
	var won := int(bool(entry.get("won", false)))
	var round_wins := _entry_round_wins(entry)
	var overtimes := int(rounds > MatchFormat.regulation(version))
	var mvps := int(str(card.get("mvp_id", "")) == participant_id)
	var amounts := {
		"matches": 1, "wins": won, "rounds": rounds, "round_wins": round_wins,
		"kills": kills, "deaths": deaths, "assists": assists, "damage": damage,
		"headshots": headshots, "multi": multi, "kas": kas, "overtimes": overtimes,
		"mvps": mvps
	}
	for key in amounts:
		if bucket.has(key):
			bucket[key] = maxi(0, int(bucket[key]) - int(amounts[key]))
	StatRepair.subtract_rating(bucket,entry)
	if StatRepair.valid_side_counts(entry.get("side_stats",{}),rounds,round_wins):
		StatRepair.subtract_sides(bucket,entry["side_stats"])
	if bucket.has("rating_sum") and _valid_number(entry.get("rating")):
		bucket["rating_sum"] = maxf(0.0, float(bucket["rating_sum"]) - float(entry["rating"]))
	if bucket.get("format_records") is Dictionary:
		var formats: Dictionary = bucket["format_records"]
		var label := MatchFormat.label(version)
		if formats.get(label, {}) is Dictionary and formats.has(label):
			var format_row: Dictionary = formats[label]
			format_row["matches"] = maxi(0, int(format_row.get("matches", 0)) - 1)
			formats[label] = format_row


static func _subtract_stats_owner(owner: Dictionary, entry: Dictionary, card: Dictionary, participant_id: String) -> void:
	var totals: Variant = owner.get("stats_totals", {})
	if totals is Dictionary:
		_subtract_bucket(totals, entry, card, participant_id)
	var maps: Variant = owner.get("map_stats", {})
	var map_name := str(entry.get("map", card.get("map", "")))
	if maps is Dictionary and maps.has(map_name) and maps[map_name] is Dictionary:
		var bucket: Dictionary = maps[map_name]
		_subtract_bucket(bucket, entry, card, participant_id)
		maps[map_name] = bucket


static func _elo_delta_for(entry: Dictionary, card: Dictionary, participant_id: String) -> int:
	var delta := _elo_delta(entry)
	if delta != 0:
		return delta
	var participant := _card_participant(card, participant_id)
	return _elo_delta(participant)


static func _rollback_record(record: Dictionary, bad_ids: Dictionary, cards: Dictionary, participant_id: String, root_day: int, season_offset: int) -> Dictionary:
	var found: Dictionary = {}
	_collect_record_rows(record, bad_ids, found)
	if found.is_empty():
		return {"matches": 0, "elo_reverted": 0, "records": 0}

	var candidates: Array = []
	var enriched: Dictionary = {}
	for match_id in found.keys():
		var card: Dictionary = cards.get(match_id, {}) if cards.get(match_id, {}) is Dictionary else {}
		var entry := _enrich_entry(found[match_id], card, participant_id)
		var last: Variant=record.get("last_match",{})
		if participant_id=="you" and last is Dictionary and str(last.get("profile_match_id",""))==str(match_id):
			var exact := StatRepair.side_counts(last)
			if not exact.is_empty(): entry["side_stats"]=exact
		enriched[match_id] = entry
		candidates.append(entry)

	var old_history: Array = record.get("history", []).duplicate(true) if record.get("history", []) is Array else []
	var removed_history: Dictionary = {}
	if record.get("history") is Array:
		record["history"] = _filter_rows(record["history"], bad_ids, candidates.duplicate(true), participant_id == "you", removed_history)
	for key in ["faceit_history", "match_archive"]:
		if record.get(key) is Array:
			record[key] = _filter_id_rows(record[key], bad_ids)

	var payload: Dictionary = record.get("faceit_account_payload", {}) if record.get("faceit_account_payload", {}) is Dictionary else {}
	var old_payload_history: Array = payload.get("history", []).duplicate(true) if payload.get("history", []) is Array else []
	var removed_payload_history: Dictionary = {}
	if payload.get("history") is Array:
		payload["history"] = _filter_rows(payload["history"], bad_ids, candidates.duplicate(true), participant_id == "you", removed_payload_history)
	for key in ["faceit_history", "match_archive"]:
		if payload.get(key) is Array:
			payload[key] = _filter_id_rows(payload[key], bad_ids)

	var removed_wins := 0
	var removed_losses := 0
	var elo_reverted := 0
	for match_id in enriched.keys():
		var entry: Dictionary = enriched[match_id]
		var card: Dictionary = cards.get(match_id, {}) if cards.get(match_id, {}) is Dictionary else {}
		var won := bool(entry.get("won", false))
		removed_wins += int(won)
		removed_losses += int(not won)
		var delta := _elo_delta_for(entry, card, participant_id)
		_adjust_season(record, entry, delta, root_day, season_offset)
		if _elo_survives_season_reset(record, entry, root_day, season_offset):
			elo_reverted += delta
		_subtract_stats_owner(record, entry, card, participant_id)
		var detailed: Variant = record.get("faceit_detailed_stats", {})
		if detailed is Dictionary:
			_subtract_stats_owner(detailed, entry, card, participant_id)
		if not payload.is_empty():
			_subtract_stats_owner(payload, entry, card, participant_id)

	if record.has("matches") and _valid_number(record["matches"]):
		record["matches"] = maxi(0, int(record["matches"]) - enriched.size())
	if record.has("wins") and _valid_number(record["wins"]):
		record["wins"] = maxi(0, int(record["wins"]) - removed_wins)
	if record.has("losses") and _valid_number(record["losses"]):
		record["losses"] = maxi(0, int(record["losses"]) - removed_losses)
	var result_totals: Variant = record.get("faceit_result_totals", {})
	if result_totals is Dictionary:
		if result_totals.has("wins"):
			result_totals["wins"] = maxi(0, int(result_totals["wins"]) - removed_wins)
		if result_totals.has("losses"):
			result_totals["losses"] = maxi(0, int(result_totals["losses"]) - removed_losses)
	if payload.has("wins"):
		payload["wins"] = maxi(0, int(payload["wins"]) - removed_wins)
	if payload.has("losses"):
		payload["losses"] = maxi(0, int(payload["losses"]) - removed_losses)

	if record.has("elo") and _valid_number(record["elo"]):
		record["elo"] = maxi(400, int(record["elo"]) - elo_reverted)
	if record.has("streak") and _valid_number(record["streak"]):
		record["streak"] = _streak_after(int(record["streak"]), old_history, record.get("history", []), removed_history)
	if payload.has("streak") and _valid_number(payload["streak"]):
		payload["streak"] = _streak_after(int(payload["streak"]), old_payload_history, payload.get("history", []), removed_payload_history)
	var detailed_after: Variant = record.get("faceit_detailed_stats", {})
	if detailed_after is Dictionary and detailed_after.has("streak"):
		detailed_after["streak"] = _streak_after(int(detailed_after.get("streak", 0)), old_history, record.get("history", []), removed_history)

	if record.has("last_match") and record["last_match"] is Dictionary and bad_ids.has(str(record["last_match"].get("profile_match_id", ""))):
		record["last_match"] = {}
	if payload.has("last_match") and payload["last_match"] is Dictionary and bad_ids.has(str(payload["last_match"].get("profile_match_id", ""))):
		payload["last_match"] = {}
	if record.has("faceit_account_payload"):
		record["faceit_account_payload"] = payload

	return {"matches": enriched.size(), "elo_reverted": elo_reverted, "records": 1}


static func _remove_match_references(career: Dictionary, bad_ids: Dictionary) -> void:
	for key in ["link_channels", "link_groups"]:
		var value: Variant = career.get(key)
		if value is Dictionary or value is Array:
			career[key] = _filter_reference_tree(value, bad_ids)


static func _filter_reference_tree(value: Variant, bad_ids: Dictionary) -> Variant:
	if value is Array:
		var result: Array = []
		for item in value:
			if item is Dictionary:
				var match_id := str(item.get("profile_match_id", item.get("match_id", "")))
				if bad_ids.has(match_id):
					continue
			result.append(_filter_reference_tree(item, bad_ids))
		return result
	if value is Dictionary:
		var result: Dictionary = value.duplicate(true)
		for key in result.keys():
			var child: Variant = result[key]
			if child is Array or child is Dictionary:
				result[key] = _filter_reference_tree(child, bad_ids)
		return result
	return value
