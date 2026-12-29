extends RefCounted

const SimBatch = preload("res://scripts/simulation_batches.gd")
const CombatInputSnapshot = preload("res://scripts/match_input_snapshot.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const LinkIdentity = preload("res://scripts/identity_link.gd")
const LinkProfileStatus = preload("res://scripts/link_profile_status.gd")
const MatchIdentity = preload("res://scripts/identity_match_session.gd")
const BackgroundIdentity = preload("res://scripts/identity_background_settlement.gd")
const BackgroundContract = preload("res://scripts/identity_background_contract.gd")
const BackgroundReceipt = preload("res://scripts/identity_background_receipt.gd")
const IdentityCheckpoint = preload("res://scripts/identity_checkpoint.gd")
const RankedPolicy = preload("res://scripts/ranked_search_policy.gd")
const LiveBand = preload("res://scripts/ranked_live_band.gd")
const RankedGrief = preload("res://scripts/ranked_grief.gd")
const Special = preload("res://scripts/special_npc.gd")
const CSMeta = preload("res://scripts/cs_meta.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const RankedContacts = preload("res://scripts/faceit_npc_contacts.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const LFG = preload("res://scripts/underground_lfg.gd")
const RatingModel = preload("res://scripts/match_rating.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const RecentStats = preload("res://scripts/faceit_recent_stats.gd")
const Respect = preload("res://scripts/player_respect.gd")
const Followers = preload("res://scripts/faceit_followers.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Batch = preload("res://scripts/npc_match_batch.gd")
const Prehistory = preload("res://scripts/world_prehistory.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Headshots = preload("res://scripts/match_performance.gd")
const GameData = preload("res://scripts/game_data.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Roles = preload("res://scripts/role_system.gd")
const Life = preload("res://scripts/living_world.gd")
const Generations = preload("res://scripts/npc_generations.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const AntiCheat = preload("res://scripts/faceit_anticheat.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const RosterLookup = preload("res://scripts/roster_lookup.gd")
const BASE_POPULATION := Streamers.BASE_POPULATION
const POPULATION := Streamers.TOTAL
const PRE_EXPANSION_POPULATION := 1155
const FLOOR := 400
const PARTY_LIMIT := Rules.PARTY_LIMIT
const ACCOUNT_BUYER_CHANCE := 0.015
const ACCOUNT_BUYER_COUNT := 12
const ACCOUNT_BUYER_MIN_ELO := 2600
const ACCOUNT_BUYER_MAX_GAP := 400
const ACCOUNT_BUYER_LABEL := "Potential account buyer"
const SQUAD_NAMES := []
const COUNTRIES := ["EU"]
const PREFIXES := ["ash", "neo", "drift", "zero", "pixel", "koi", "sable", "nox", "vex", "volt", "flux", "mako", "lynx", "echo", "rime", "kaze", "sol", "mori", "aero", "shade", "nova", "wisp", "byte", "rune", "coil", "sora", "nori", "frost", "kilo", "raze", "haze", "kairo", "juno", "taro", "orbit", "dusk", "luma", "ace", "onyx", "quill"]
const SUFFIXES := ["x", "z", "iq", "e", "1", "7", "9", "en", "ix", "o", "a", "er", "zz", "v", "k", "ik", "s", "y", "u", "n", "ex", "on", "is", "io", "ax", "99", "17"]

# Presentation uses observable results, never the hidden purchased-account
# flag. The internal matchmaking predicate retains its original criteria.
static func public_rating_anomaly(p: Dictionary,recent: Dictionary={}) -> bool:
	if int(p.get("elo",0))<ACCOUNT_BUYER_MIN_ELO: return false
	var sample := stats(p) if recent.is_empty() else recent
	return int(sample.get("count",0))>=10 and float(sample.get("kd",0.0))<=0.80 and (float(sample.get("adr",-1.0))<0.0 or float(sample["adr"])<=70.0)

static func potential_account_buyer(p: Dictionary, recent: Dictionary = {}) -> bool:
	return bool(p.get("account_buyer",false)) and public_rating_anomaly(p,recent)

static func rare_account_buyer_roll(rng: RandomNumberGenerator) -> bool:
	return rng.randf() < ACCOUNT_BUYER_CHANCE

static func player_profile(career: Dictionary) -> Dictionary:
	var roles := Roles.player_data(career)
	var development := Attributes.ensure(career, "you")
	return {"condition": Form.ensure(career,"you"), "dynamic_career": career.get("dynamic_career",{}), "ranked_psychology":career.get("ranked_psychology",{}), "development": development, "preferred_role": roles["preferred_role"], "role_skills": roles["role_skills"], "role_matches": roles["role_matches"], "id": "you", "name": Accounts.nickname(career), "account_id": Accounts.active_id(career), "country": Rules.social(career)["country"], "elo": int(career.get("elo", 650)), "skill": float(career.get("skill", 34.0)), "matches": int(career.get("matches", 0)), "history": career.get("faceit_history", [])}

static func ladder(career: Dictionary) -> Array:
	var entries: Array = career.get("faceit_players", []).filter(func(p):return not bool(p.get("faceit_no_account",false))).map(func(p):return Accounts.primary_profile(p))
	if Accounts.has_account(career):
		entries.append(player_profile(career))
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["elo"]) == int(b["elo"]):
			return str(a["id"]) < str(b["id"])
		return int(a["elo"]) > int(b["elo"]))
	return entries

static func account_entries(career: Dictionary) -> Array:
	# Preserve roster order without a separate filtered array.
	var entries: Array=[]
	for p in career.get("faceit_players",[]):
		if not bool(p.get("faceit_no_account",false)):
			entries.append(Accounts.primary_profile(p))
	if Accounts.has_account(career):
		entries.append(player_profile(career))
	entries.append_array(Accounts.npc_profiles(career))
	return entries

static func account_ladder(career: Dictionary) -> Array:
	var entries := account_entries(career)
	entries.sort_custom(RosterLookup.precedes)
	return entries

# One profile rank is an order statistic, not a full sorted leaderboard.
static func account_rank(career: Dictionary, id: String) -> int:
	var target := profile(career,id)
	if target.is_empty(): return 0
	var elo := int(target["elo"])
	var entries: Array = career.get("faceit_players",[]).filter(func(p):return not bool(p.get("faceit_no_account",false)))
	if Accounts.has_account(career):
		entries.append(player_profile(career))
	entries.append_array(Accounts.npc_profiles(career))
	return account_rank_in(entries,id,elo)

# A profile that also draws the comparison already has these exact accounts.
# Count rather than use the first index: preserve the legacy duplicate-ID rule.
static func account_rank_in(entries: Array, id: String, elo: int) -> int:
	var found := false
	var rank := 1
	for p in entries:
		var other := str(p["id"])
		if other==id:
			found = true
		elif int(p["elo"])>elo or (int(p["elo"])==elo and other<id):
			rank+=1
	return rank if found else 0

# Do not convert an incomplete legacy row to a zero-death match.

static func stats(profile: Dictionary,period: String = "all",include_split: bool = false) -> Dictionary:
	return RecentStats.stats(profile,period,include_split)

static func squad(career: Dictionary) -> Array:
	return career.get("faceit_players", []).slice(0, 4)

static func average(team: Array) -> float:
	var total := 0.0
	for p in team:
		total += float(p["elo"])
	return total / maxf(1.0, team.size())

static func expected(ours: float, theirs: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (theirs - ours) / 400.0))

static func reward(ours: float, theirs: float, won: bool, mixed: bool = false) -> int:
	# Mixed-rank friend sessions use a smaller, symmetric rating stake.
	var k := 20 if mixed else 50
	var gain := clampi(roundi(float(k) * (1.0 - expected(ours, theirs))), 1, k-1)
	return gain if won else gain - k

static var native_assembly:=OS.get_environment("NR_FACEIT_NATIVE_ASSEMBLY")!="0"

static func recent_loss_streak(p: Dictionary) -> int:
	var history: Variant=p.get("history",[])
	if not history is Array: return 0
	var losses:=0
	for index in range(history.size()-1,-1,-1):
		var row: Variant=history[index]
		if not row is Dictionary or not row.get("won") is bool or row["won"]: break
		losses+=1
		if losses>=3: break
	return losses

static func _snapshot(team: Array, ranks: Dictionary, career: Dictionary = {}) -> Array:
	var out: Array = []
	for p in team:
		Roles.init_profile(p)
		# Stats reads history without mutating it; reuse the same result for the badge.
		var recent := stats(p)
		out.append({"dynamic_career":{"motivation":p.get("dynamic_career",{}).get("motivation",70.0)},"ranked_psychology":p.get("ranked_psychology",{}).duplicate(true),"_ac_mode":AntiCheat.mode(p),"_ac_model":AntiCheat.EFFECTS_VERSION,"condition": CombatInputSnapshot.field("condition",Form.ensure(p)), "development": CombatInputSnapshot.field("development",Attributes.ensure(p)), "preferred_role": p["preferred_role"], "role_skills": p["role_skills"].duplicate(true), "role_matches": p["role_matches"].duplicate(true), "id": p["id"], "name": p["name"], "elo": p["elo"], "country": p["country"], "skill": p["skill"], "matches": p["matches"], "rank": ranks[p["id"]], "respect": Respect.score(career,p,int(ranks[p["id"]]),true), "stats": recent, "account_id": str(p.get("account_id", "")), "potential_smurf": Accounts.suspected(p, recent), "account_buyer": bool(p.get("account_buyer", false)), "potential_account_buyer": potential_account_buyer(p), "form": float(p.get("career_life", {}).get("form", 0.0)), "club": "" if bool(p.get("is_alias", false)) else str(p.get("career_life", {}).get("club", ""))})
		out.back()["grief_protected"]=RankedGrief.protected_player(p)
		out.back()["recent_loss_streak"]=recent_loss_streak(p)
	return out

static func _append(profile: Dictionary, entry: Dictionary, delta: int, totals: Accounts.DetailStats.LiveTotals=null,prepared_elo: int=-1) -> void:
	var old_elo := int(profile["elo"])
	profile["elo"] = prepared_elo if prepared_elo>=FLOOR else maxi(FLOOR, old_elo + delta)
	if not entry.has("elo_before"): entry["elo_before"]=old_elo
	entry["elo_after"]=int(profile["elo"])
	entry["elo_delta_actual"]=int(profile["elo"])-old_elo
	var match_day := int(entry.get("day",0))
	if match_day>0:
		var period := Rules.season_period(match_day)
		RecentStats.record_season_peak(profile,entry,period,(period-1)*Rules.SEASON_DAYS+1)
	if profile.has("career_life"):
		var peak:=maxi(int(profile.career_life.peak_elo),int(profile.get("peak_elo",old_elo)))
		if match_day>0 and int(profile.elo)>maxi(old_elo,peak) and not profile.get("is_alias",false):
			preload("res://scripts/match_controller_rules.gd").milestone(profile,"PEAK",match_day)
		profile["career_life"]["peak_elo"] = maxi(int(profile["career_life"]["peak_elo"]), int(profile["elo"]))
	if profile.has("peak_elo"):
		profile["peak_elo"] = maxi(int(profile["peak_elo"]), int(profile["elo"]))
	Accounts.record_result(profile,bool(entry.get("won",false)))
	profile["matches"] = int(profile["matches"]) + 1
	Accounts.DetailStats.record_match(profile,entry,delta,totals)
	if profile.has("faceit_account_payload"):
		var payload: Dictionary=profile["faceit_account_payload"]
		var archive: Array=payload.get("history",[])
		archive.append(entry.duplicate(true))
		payload["history"]=archive.slice(maxi(0,archive.size()-20))
	var history: Array = profile["history"]
	history.append(entry)
	if not bool(profile.get("is_alias",false)) and profile.has("career_life"):
		Chronicle.match_result(profile,entry,int(entry.get("day",1)),"FACEIT")
	while history.size() > 20:
		history.pop_front()

const NewsSnapshot = preload("res://scripts/news_event_snapshot.gd")
const MatchParties = preload("res://scripts/match_party_snapshot.gd")
const MonthlyLadder = preload("res://scripts/faceit_monthly_ladder.gd")
const MatchArchive = preload("res://scripts/profile_match_archive.gd")
const MatchDate = preload("res://scripts/match_datetime.gd")
const LinkChannels = preload("res://scripts/link_channel_store.gd")
const TrainingPlan = preload("res://scripts/npc_training_plan.gd")
const DarknetDuo = preload("res://scripts/darknet_duo.gd")

# Validate all stamped NPC slots before any player or world counters change.
static func matches_npc_sessions(career: Dictionary, lobby: Dictionary) -> bool:
	return npc_session_mismatch(career,lobby).is_empty()

static func npc_session_mismatch(career: Dictionary, lobby: Dictionary) -> String:
	if not lobby.has(MatchIdentity.KEY): return ""
	for side in ["ours","theirs"]:
		for member in lobby.get(side,[]):
			if not member is Dictionary: return "INVALID_ROSTER"
			var id := str(member.get("id",""))
			if id=="you": continue
			var person := RosterLookup.active(career.get("faceit_players",[]),Accounts.owner_id(id))
			if not MatchIdentity.matches_npc(career,lobby,id,person): return id if not id.is_empty() else "EMPTY_SLOT"
	return ""

static func profile(career: Dictionary, id: String) -> Dictionary:
	if id == "you":
		return player_profile(career)
	if id.begins_with("npc_alt_"):
		return Accounts.npc_profile(career, id)
	var active := RosterLookup.active(career.get("faceit_players",[]),id)
	return Generations.archived(career,id) if active.is_empty() else Accounts.primary_profile(active)

# Freeze match-relevant data without duplicating long career histories.
static func live_snapshot(p: Dictionary) -> Dictionary:
	var out := {}
	for key in ["id","name","elo","skill","development","condition","preferred_role","role_skills","role_matches","role","role_skill","ct_position","account_buyer","potential_account_buyer","is_alias","respect","npc_category","streamer_pack","npc_occupation","npc_occupation_label_ru","npc_occupation_label_en","performer_schedule_profile","life_preferences","country","matches","population_slot","public_handle","reference_stats","_ac_mode","ranked_psychology","darknet_duo_partner"]:
		if p.has(key):
			var value = p[key]
			out[key] = CombatInputSnapshot.field(key,value)
	out["_ac_mode"]=AntiCheat.mode(p)
	out["_ac_model"]=AntiCheat.EFFECTS_VERSION
	out["dynamic_career"]={"motivation":p.get("dynamic_career",{}).get("motivation",70.0)}
	var life: Dictionary = p.get("career_life",{})
	out["career_life"] = {"club":life.get("club",""),"mix":life.get("mix","")}
	if life.has("club_tier"): out["career_life"]["club_tier"] = life["club_tier"]
	# The history scan is unnecessary for accounts outside the exact public criteria.
	out["potential_smurf"] = Accounts.suspicion_eligible(p) and Accounts.suspected(p,stats(p))
	out["grief_protected"]=RankedGrief.protected_player(p)
	return out

static func live_ids(career: Dictionary) -> Array:
	var ids: Array=[]
	_scan_live_members(career,ids)
	return ids

# One dispatch snapshot, not an availability cache. Preserve both views:
# match assembly checks the presented slots and the queue checks owners.
static var native_live_members:=OS.get_environment("NR_FACEIT_NATIVE_MEMBERS")!="0"

static func live_member_sets(active: Array) -> Dictionary:
	if native_live_members and not active.is_empty() and ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_live_members_v1"):
		var sets: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_live_members_v1",active)
		if sets is Dictionary and sets.get("busy") is Dictionary and sets.get("owners") is Dictionary:
			return sets
	return {}

static func live_busy_ids(career: Dictionary,owners: Dictionary) -> Dictionary:
	var live: Variant=career.get("live_faceit")
	var active: Variant=live.get("active") if live is Dictionary else null
	if active is Array:
		var sets:=live_member_sets(active)
		if not sets.is_empty():
			owners.merge(sets["owners"],true)
			return sets["busy"]
	return _scan_live_members(career,null,owners)

static func _scan_live_members(career: Dictionary,ordered: Variant,owners: Variant=null) -> Dictionary:
	var seen := {}
	var live: Dictionary = career.get("live_faceit", {}) if career.get("live_faceit", {}) is Dictionary else {}
	var games: Variant = live.get("active",[])
	if not games is Array: return seen
	for game in games:
		if not game is Dictionary: continue
		var lobby: Dictionary = game.get("lobby", {}) if game.get("lobby", {}) is Dictionary else {}
		if not lobby.get("ours",[]) is Array or not lobby.get("theirs",[]) is Array:
			continue
		# Preserve side order and alias/owner emission, without allocating a joined array.
		for side in ["ours","theirs"]:
			for p in lobby.get(side,[]):
				if not p is Dictionary or not p.has("id"): continue
				var id := str(p["id"])
				if ordered!=null: ordered.append(id)
				seen[id]=true
				var owner := Accounts.owner_id(id)
				if owner != id and not seen.has(owner):
					if ordered!=null: ordered.append(owner)
					seen[owner]=true
				if owners!=null: owners[owner]=true
	return seen

static func _record_party_social(career: Dictionary, lobby: Dictionary, won: bool, rng: RandomNumberGenerator, by_id: Dictionary, board: Array=[],at: int=-2147483648) -> void:
	# The settlement already indexed the active roster. Reuse it for both
	# social passes, including aliases resolved to their owner.
	var teams := [[],[]]
	for side in range(2):
		for row in lobby.get("ours" if side==0 else "theirs",[]):
			var id := Accounts.owner_id(str(row.get("id","")))
			if by_id.has(id):
				teams[side].append(by_id[id])
	if not teams[0].is_empty() and not teams[1].is_empty():
		Life.social_match(teams[0],teams[1],won,rng,career)
	Life.party_match(career,lobby,won,rng,by_id)
	LFG.finish(career,lobby,won,by_id,board,at)

static var live_batch_stats:=OS.get_environment("NR_FACEIT_BATCH_STATS")!="0"
static var live_batch_growth:=OS.get_environment("NR_FACEIT_BATCH_GROWTH")!="0"
