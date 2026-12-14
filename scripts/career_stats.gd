extends RefCounted
const RatingModel = preload("res://scripts/match_rating.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const StatRepair = preload("res://scripts/combat_stat_reconciliation.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")

const GameData = preload("res://scripts/game_data.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Headshots = preload("res://scripts/match_performance.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const MAPS = ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const ROLES = ["ENTRY", "RIFLER", "SUPPORT", "AWP", "IGL"]
const COUNTERS = ["matches", "wins", "rounds", "round_wins", "kills", "deaths", "assists", "damage", "headshots", "multi", "kas", "ct_rounds", "ct_wins", "t_rounds", "t_wins", "mvps", "overtimes"]
const ROLE_KD_HISTORY_VERSION := 1

static func empty_stats() -> Dictionary:
	var data := {"rating_sum": 0.0, "best_kills": 0, "best_rating": 0.0}
	for key in COUNTERS:
		data[key] = 0
	return data

static func safe_stats(value: Variant) -> Dictionary:
	var bucket: Dictionary = value.duplicate() if value is Dictionary else {}
	Schema.fill(bucket,empty_stats())
	return bucket

static func format_records(bucket: Dictionary) -> Dictionary:
	# Before the first MR15 map, existing aggregate records belong to MR12.
	if bucket.get("format_records") is Dictionary:
		return bucket["format_records"]
	return {"MR12":{"matches":int(bucket.get("matches",0)),"best_kills":int(bucket.get("best_kills",0)),"best_rating":float(bucket.get("best_rating",0.0))}}

static func ratio(n: float, d: float) -> String:
	return "%.2f" % (n / d) if d > 0 else "—"

static func percent(n: float, d: float) -> String:
	return "%.1f%%" % (100.0 * n / d) if d > 0 else "—"

static func side_percent(bucket: Dictionary,side: String) -> String:
	if not StatRepair.side_consistent(bucket): return "—"
	return percent(float(bucket.get(side+"_wins",0)),float(bucket.get(side+"_rounds",0)))


static func _valid_role_counter(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 and floorf(float(value))==float(value)

static func _role_kd_row_key(entry: Dictionary) -> String:
	var match_id := str(entry.get("profile_match_id",""))
	if not match_id.is_empty():
		return "match:"+match_id
	return "legacy:%s|%s|%s|%s|%s|%s|%s" % [str(entry.get("day","")),str(entry.get("number",entry.get("matches",""))),str(entry.get("map","")),str(entry.get("opponent","")),str(entry.get("score","")),str(entry.get("role","")),"%s/%s" % [str(entry.get("kills","")),str(entry.get("deaths",""))]]

# Match history and the short recent feed overlap. Merge them by recorded
# match identity so legacy saves gain any extra known rows without double count.
static func _role_kd_rows(career: Dictionary) -> Array:
	var result: Array=[]
	var seen: Dictionary={}
	for key in ["match_archive","faceit_history"]:
		var raw_rows: Variant=career.get(key,[])
		if not raw_rows is Array: continue
		for raw in raw_rows:
			if not raw is Dictionary: continue
			var entry: Dictionary=raw
			var identity := _role_kd_row_key(entry)
			if seen.has(identity): continue
			seen[identity]=true
			result.append(entry)
	return result


static func _add_role_kd_row(daily: Dictionary, raw: Variant) -> void:
	if not raw is Dictionary: return
	var entry: Dictionary=raw
	if bool(entry.get("generated_history",false)) or entry.has("prehistory_id"): return
	var role := str(entry.get("role","")).to_upper()
	if not role in ROLES: return
	var raw_day: Variant=entry.get("day")
	var raw_kills: Variant=entry.get("kills")
	var raw_deaths: Variant=entry.get("deaths")
	if not _valid_role_counter(raw_day) or int(raw_day)<=0 or not _valid_role_counter(raw_kills) or not _valid_role_counter(raw_deaths): return
	var day_key := str(int(raw_day))
	var raw_day_data: Variant=daily.get(day_key,{})
	var day_data: Dictionary=raw_day_data if raw_day_data is Dictionary else {}
	var raw_role_data: Variant=day_data.get(role,{})
	var role_data: Dictionary=raw_role_data if raw_role_data is Dictionary else {}
	var previous_kills: Variant=role_data.get("kills",0)
	var previous_deaths: Variant=role_data.get("deaths",0)
	var previous_matches: Variant=role_data.get("matches",0)
	role_data["kills"]=(int(previous_kills) if _valid_role_counter(previous_kills) else 0)+int(raw_kills)
	role_data["deaths"]=(int(previous_deaths) if _valid_role_counter(previous_deaths) else 0)+int(raw_deaths)
	role_data["matches"]=(int(previous_matches) if _valid_role_counter(previous_matches) else 0)+1
	day_data[role]=role_data
	daily[day_key]=day_data

static func _prune_role_kd_daily(daily: Dictionary,current_day: int) -> void:
	var oldest_day := maxi(1,current_day-364)
	for raw_day in daily.keys():
		var day_key := str(raw_day)
		if not day_key.is_valid_int() or int(day_key)<oldest_day:
			daily.erase(raw_day)

# First upgraded match rebuilds the rolling ledger from the retained archive,
# which already includes that just-settled map. Later matches append once.
static func _record_role_kd_daily(career: Dictionary,latest_entry: Dictionary) -> void:
	var raw_daily: Variant=career.get("role_kd_daily",{})
	var daily: Dictionary=raw_daily if raw_daily is Dictionary else {}
	if int(career.get("role_kd_daily_version",0))!=ROLE_KD_HISTORY_VERSION or not raw_daily is Dictionary:
		daily={}
		for row in _role_kd_rows(career):
			_add_role_kd_row(daily,row)
		career["role_kd_daily_version"]=ROLE_KD_HISTORY_VERSION
	else:
		_add_role_kd_row(daily,latest_entry)
	_prune_role_kd_daily(daily,int(career.get("day",1)))
	career["role_kd_daily"]=daily

# K/D is based on the role recorded for each completed map, not today's
# preferred role. Windows are inclusive and measured in in-game calendar days.
static func role_kd(career: Dictionary,role: String,window_days: int,current_day: int=-1) -> Dictionary:
	var selected_role := role.to_upper()
	return role_kd_windows(career,[selected_role],[window_days],current_day)[selected_role][window_days]

# One read-only pass per view, not one archive merge per role per period.
# The result contains scalar totals only; it is not attached to the career.
static func role_kd_windows(career: Dictionary,roles: Array,periods: Array,current_day: int=-1) -> Dictionary:
	var end_day := maxi(1,current_day if current_day>0 else int(career.get("day",1)))
	var earliest := end_day
	var totals: Dictionary={}
	for role in roles:
		var windows: Dictionary={}
		for period in periods:
			var start_day := maxi(1,end_day-maxi(1,int(period))+1)
			earliest=mini(earliest,start_day)
			windows[int(period)]={"kills":0,"deaths":0,"matches":0,"kd":-1.0,"available":false,"start_day":start_day,"end_day":end_day}
		totals[str(role).to_upper()]=windows
	var raw_daily: Variant=career.get("role_kd_daily",{})
	if int(career.get("role_kd_daily_version",0))==ROLE_KD_HISTORY_VERSION and raw_daily is Dictionary:
		for raw_day in raw_daily:
			var day_key := str(raw_day)
			if not day_key.is_valid_int(): continue
			var day := int(day_key)
			if day<earliest or day>end_day: continue
			var day_data: Variant=raw_daily[raw_day]
			if not day_data is Dictionary: continue
			for role in totals:
				var role_data: Variant=day_data.get(role)
				if role_data is Dictionary:
					_add_role_windows(totals[role],day,role_data,role_data.get("matches"))
	else:
		for raw_row in _role_kd_rows(career):
			if not raw_row is Dictionary: continue
			var entry: Dictionary=raw_row
			if bool(entry.get("generated_history",false)) or entry.has("prehistory_id"): continue
			var recorded := str(entry.get("role","")).to_upper()
			if not totals.has(recorded): continue
			var raw_day: Variant=entry.get("day")
			if not _valid_role_counter(raw_day) or int(raw_day)<earliest or int(raw_day)>end_day: continue
			_add_role_windows(totals[recorded],int(raw_day),entry,1)
	for role in totals:
		for period in totals[role]:
			var bucket: Dictionary=totals[role][period]
			var deaths := int(bucket["deaths"])
			bucket["available"]=int(bucket["matches"])>0 and deaths>0
			bucket["kd"]=float(bucket["kills"])/float(deaths) if deaths>0 else -1.0
	return totals

static func _add_role_windows(windows: Dictionary,day: int,row: Dictionary,matches: Variant) -> void:
	var kills: Variant=row.get("kills")
	var deaths: Variant=row.get("deaths")
	if not _valid_role_counter(kills) or not _valid_role_counter(deaths) or not _valid_role_counter(matches): return
	for period in windows:
		var bucket: Dictionary=windows[period]
		if day<int(bucket["start_day"]): continue
		bucket["kills"]+=int(kills)
		bucket["deaths"]+=int(deaths)
		bucket["matches"]+=int(matches)

static func build_scoreboard(career: Dictionary, result: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var names: Array = [str(career.get("player_name", "ROOKIE")), "f0x", "mellow", "rune", "vex", "enemy-1", "enemy-2", "enemy-3", "enemy-4", "enemy-5"]
	for tier in GameData.scene_rosters():
		for team in tier["teams"]:
			if team["name"] == result["opponent"]:
				for j in range(5):
					names[5+j] = team["players"][j]
	var lobby: Dictionary = result.get("lobby", {})
	var profiles: Array = []
	if not lobby.is_empty():
		profiles = lobby["ours"] + lobby["theirs"]
	var players: Array[Dictionary] = []
	for i in range(10):
		var profile: Dictionary = profiles[i] if profiles.size() == 10 else {}
		players.append({"id": profile.get("id", "you" if i == 0 else "local_%d" % i), "name": profile.get("name", names[i]), "role": str(profile.get("role",profile.get("preferred_role",career.get("preferred_role",ROLES[i%5]) if i==0 else ROLES[i%5]))), "team": 0 if i < 5 else 1, "kills": 0, "deaths": 0, "assists": 0, "damage": 0, "headshots": 0, "multi": 0, "kas": 0})
	var skill := clampf(float(career.get("skill", 34.0)), 0.0, 100.0)
	var rounds: Array = result["rounds"]
	for round_data in rounds:
		var kills: Array[int] = [int(round_data["our_kills"]), int(round_data["enemy_kills"])]
		var rk: Array[int] = []
		var rd: Array[int] = []
		var ra: Array[int] = []
		rk.resize(10)
		rd.resize(10)
		ra.resize(10)
		rk.fill(0)
		rd.fill(0)
		ra.fill(0)
		for side in range(2):
			var start := side * 5
			var victims: Array[int] = [0, 1, 2, 3, 4]
			for j in range(kills[side]):
				var shooter := start + rng.randi_range(0, 4)
				if profiles.size() == 10:
					var candidates: Array[int] = []
					for k in range(start, start+5):
						for weight in range(maxi(1, roundi(float(profiles[k]["skill"])/12.0))):
							candidates.append(k)
					shooter = candidates[rng.randi_range(0, candidates.size()-1)]
				elif side == 0 and rng.randf() < skill / 400.0:
					shooter = 0
				var victim_index := rng.randi_range(0, victims.size() - 1)
				var victim: int = (1 - side) * 5 + victims[victim_index]
				victims.remove_at(victim_index)
				rk[shooter] += 1
				rd[victim] = 1
				players[shooter]["damage"] += rng.randi_range(70, 100)
				var shooting_profile: Dictionary = profiles[shooter] if profiles.size()==10 else {"skill":skill if shooter==0 else 55.0,"role":players[shooter]["role"]}
				if rng.randf() < Headshots.aggregate_headshot_chance(shooting_profile):
					players[shooter]["headshots"] += 1
				if rng.randf() < 0.38:
					var helper := start + (shooter - start + rng.randi_range(1, 4)) % 5
					ra[helper] += 1
					players[helper]["damage"] += rng.randi_range(10, 30)
		for i in range(10):
			players[i]["kills"] += rk[i]
			players[i]["deaths"] += rd[i]
			players[i]["assists"] += ra[i]
			if rk[i] >= 2:
				players[i]["multi"] += 1
			if rk[i] > 0 or ra[i] > 0 or rd[i] == 0:
				players[i]["kas"] += 1
	var count := maxf(1.0, float(rounds.size()))
	for player in players:
		player["rounds"] = rounds.size()
		player["rating"] = RatingModel.calculate(float(player["kills"]),float(player["deaths"]),float(player["assists"]),float(player["kas"])/count,count)
	return players

static func record(career: Dictionary, result: Dictionary, recorded_day: int = -1, recorded_start: int = -1) -> void:
	var personal: Dictionary = result["scoreboard"][0]
	var totals: Dictionary = career.get("stats_totals", {}) if career.get("stats_totals", {}) is Dictionary else {}
	Schema.fill(totals,empty_stats())
	var maps: Dictionary = career.get("map_stats", {}) if career.get("map_stats", {}) is Dictionary else {}
	var map_name := str(result["map"])
	var map_data: Dictionary = maps.get(map_name, {}) if maps.get(map_name,{}) is Dictionary else {}
	Schema.fill(map_data,empty_stats())
	for bucket in [totals, map_data]:
		RatingV2.record_rating(bucket,personal)
		var records := format_records(bucket)
		var format := MatchFormat.label(MatchFormat.version_of(result))
		var record: Dictionary = records.get(format,{"matches":0,"best_kills":0,"best_rating":0.0})
		record["matches"] = int(record.get("matches",0))+1
		record["best_kills"] = maxi(int(record.get("best_kills",0)),int(personal["kills"]))
		record["best_rating"] = maxf(float(record.get("best_rating",0.0)),float(personal["rating"]))
		records[format] = record
		bucket["format_records"] = records
		bucket["matches"] += 1
		bucket["wins"] += int(bool(result["won"]))
		bucket["rounds"] += result["rounds"].size()
		bucket["round_wins"] += int(result["our_score"])
		bucket["overtimes"] += int(result["rounds"].size() > MatchFormat.regulation(MatchFormat.version_of(result)))
		bucket["mvps"] += int(int(result.get("mvp_index", -1)) == 0)
		for key in ["kills", "deaths", "assists", "damage", "headshots", "multi", "kas"]:
			bucket[key] += int(personal[key])
		bucket["rating_sum"] += float(personal["rating"])
		bucket["best_kills"] = maxi(int(bucket["best_kills"]), int(personal["kills"]))
		bucket["best_rating"] = maxf(float(bucket["best_rating"]), float(personal["rating"]))
		for round_data in result["rounds"]:
			var prefix := "ct" if round_data["side"] == "CT" else "t"
			bucket[prefix + "_rounds"] += 1
			bucket[prefix + "_wins"] += int(round_data["winner"] == "YOU")
	maps[map_name] = map_data
	career["stats_totals"] = totals
	career["map_stats"] = maps
	career["peak_elo"] = maxi(int(career.get("peak_elo", 650)), int(career["elo"]))
	var archive: Array = career.get("match_archive", [])
	archive.append({"day": recorded_day if recorded_day > 0 else int(career.get("day",1)), "number": int(career["matches"]), "map": map_name, "role": personal["role"], "form": personal.get("form",55.0), "fatigue": personal.get("fatigue",0.0), "opponent": result["opponent"], "won": result["won"], "score": "%d:%d" % [int(result["our_score"]), int(result["enemy_score"])], "elo": int(career["elo"]), "delta": int(result["elo_delta"]), "kills": personal["kills"], "deaths": personal["deaths"], "assists": personal["assists"], "rating": personal["rating"], "adr": float(personal["damage"]) / maxf(1.0, float(result["rounds"].size()))})
	RatingV2.copy_evidence(archive[-1],personal)
	var side_stats := StatRepair.side_counts(result)
	if not side_stats.is_empty(): archive[-1]["side_stats"]=side_stats
	if RatingV2.version_of(personal)==RatingV2.CURRENT:
		for field in ["damage","kas","rounds"]: archive[-1][field]=personal[field]
	archive[-1]["overtime_rules_version"]=MatchFormat.version_of(result)
	var news_card := preload("res://scripts/news_event_snapshot.gd").match_card(result)
	if not news_card.is_empty(): archive[-1]["news_match"]=news_card
	if result.has("profile_match_id"): archive[-1]["profile_match_id"]=result["profile_match_id"]
	# Rebuild the rolling role ledger before trimming the bounded archive.
	# This preserves the oldest still-retained row on the first upgraded match.
	career["match_archive"] = archive
	if recorded_start>=0:
		archive[-1]["started_at"]=recorded_start
		archive[-1]["recovery_key"]=str(result.get("_recovery_key",""))
	_record_role_kd_daily(career,archive[-1])
	if recorded_start>=0:
		archive.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			var a_day := int(a.get("day",0))
			var b_day := int(b.get("day",0))
			if a_day!=b_day: return a_day<b_day
			var a_card: Variant = a.get("news_match",{})
			var b_card: Variant = b.get("news_match",{})
			var a_time := int(a.get("started_at",a_card.get("started_at",-1) if a_card is Dictionary else -1))
			var b_time := int(b.get("started_at",b_card.get("started_at",-1) if b_card is Dictionary else -1))
			if a_time!=b_time: return a_time<b_time
			return int(a.get("number",0))<int(b.get("number",0)))
	while archive.size() > 200:
		archive.pop_front()
	career["match_archive"] = archive

# Ranking metadata is sufficient for Elo, season and match-count ordering.
# Retain the exact source profile only for the current synchronous UI build;
# never store this reference in a career or across simulation ticks.
static func ranking_profiles(career: Dictionary) -> Array:
	FaceitWorld.ensure_world(career)
	return FaceitWorld.account_ladder(career)

static func ranking_row(career: Dictionary,p: Dictionary,rank: int,include_recent: bool=true) -> Dictionary:
	var entry := {"age": int(p.get("development", {}).get("age", 0)), "id": p["id"], "name": p["name"], "country": p["country"], "elo": int(p["elo"]), "matches": int(p["matches"]), "rank": rank, "tier": GameData.tier_for_elo(int(p["elo"])), "level": FaceitRules.label(int(p["elo"])), "season_gain": FaceitRules.season_gain(career, p)}
	if include_recent:
		_fill_ranking_recent(entry,p)
	else:
		entry["_ranking_source"] = p
	return entry

static func rankings(career: Dictionary, include_recent: bool = true) -> Array:
	var table:=ranking_profiles(career)
	var rows: Array = []
	for i in range(table.size()):
		rows.append(ranking_row(career,table[i],i+1,include_recent))
	return rows

static func complete_ranking_row(entry: Dictionary) -> void:
	if not entry.has("_ranking_source"): return
	var p: Dictionary = entry["_ranking_source"]
	entry.erase("_ranking_source")
	_fill_ranking_recent(entry,p)

static func _fill_ranking_recent(entry: Dictionary,p: Dictionary) -> void:
	var recent: Dictionary = FaceitWorld.stats(p,"all",true)
	var count := int(recent["count"])
	entry.merge({"count": count, "sample_size":int(recent["sample_size"]), "kills":int(recent["kills"]), "deaths":int(recent["deaths"]), "kd_available":bool(recent["kd_available"]), "live_kd":float(recent["live_kd"]), "live_count":int(recent["live_count"]), "live_kd_available":bool(recent["live_kd_available"]), "pre_kd":float(recent["pre_kd"]), "pre_count":int(recent["pre_count"]), "pre_kd_available":bool(recent["pre_kd_available"]), "winrate": float(recent["winrate"]), "kd": float(recent["kd"]), "hs": float(recent["hs"]), "avg_kills": float(recent["avg_kills"]), "adr": float(recent["adr"]), "rating": float(recent["rating"]), "potential_smurf": Accounts.suspected(p, recent), "potential_account_buyer": FaceitWorld.potential_account_buyer(p, recent)},true)
