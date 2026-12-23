extends RefCounted

const QualificationIdentity = preload("res://scripts/identity_qualification.gd")
const RankedPolicy = preload("res://scripts/ranked_search_policy.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const Special = preload("res://scripts/special_npc.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Respect = preload("res://scripts/player_respect.gd")
const Followers = preload("res://scripts/faceit_followers.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const SeasonAwards = preload("res://scripts/faceit_season_awards.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const Communication = preload("res://scripts/identity_communication.gd")
const Reciprocity = preload("res://scripts/party_reciprocity.gd")
const OpponentReactions = preload("res://scripts/opponent_reactions.gd")
const NPCParties = preload("res://scripts/npc_parties.gd")
const LfgReview = preload("res://scripts/faceit_lfg_review.gd")
const DarknetDuo = preload("res://scripts/darknet_duo.gd")
const RankedContacts = preload("res://scripts/faceit_npc_contacts.gd")
const MAX_PARTY_SIZE := SharedQueue.MAX_PARTY_SIZE
const PARTY_LIMIT := MAX_PARTY_SIZE-1 # Other players only; the captain isn't in party_ids.
const LEVEL_MAX = [500, 750, 900, 1050, 1200, 1350, 1530, 1750, 2000]
const ELITE_ELO := 3000
const SEASON_DAYS := 182
const SEASON_RESET_THRESHOLD := 3000
const MAPS = ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const SERVERS = ["EU CENTRAL"]
const SEARCH_RANGES = [100, 400, 1000, 2000, 3500, 999999]
const NIGHT_SEARCH_RANGES = [2000, 3500, 999999]
const REGIONS = ["ALL"]
const COMMUNITIES = ["OPEN MIX", "TACTICAL HUB", "NIGHT OWLS"]

static func level(elo: int) -> int:
	for i in range(LEVEL_MAX.size()):
		if elo <= LEVEL_MAX[i]:
			return i+1
	return 10

static func label(elo: int) -> String:
	return "ELITE" if elo >= ELITE_ELO else "LVL %d" % level(elo)

# A single career identity label is shared by social cards and profile headers.
# FACEIT level remains a separate competitive rating and never replaces a pro contract.
static func professional_label(c: Dictionary,id: String) -> String:
	if id.is_empty():
		return "FREE AGENT"
	if id=="you":
		var pro: Dictionary=c.get("pro_career",{}) if c.get("pro_career",{}) is Dictionary else {}
		var contract: Dictionary=pro.get("contract",{}) if pro.get("contract",{}) is Dictionary else {}
		if not contract.is_empty():
			var tier:=str(contract.get("tier","T3")).to_upper()
			if tier in ["T1","T2","T3"]:
				return tier+" PRO"
		var amateur: Dictionary=pro.get("amateur",{}) if pro.get("amateur",{}) is Dictionary else {}
		if not amateur.is_empty() and not bool(amateur.get("archived",false)):
			return "ACADEMY"
		return "FREE AGENT"

	var person:=Accounts.owner(c,id)
	if person.is_empty():
		return "FREE AGENT"
	var market: Dictionary=c.get("club_market",{}) if c.get("club_market",{}) is Dictionary else {}
	var clubs: Dictionary=market.get("clubs",{}) if market.get("clubs",{}) is Dictionary else {}
	# The actual market roster wins over career_life tags, which may lag a transfer.
	for tag in clubs:
		var club: Dictionary=clubs[tag] if clubs[tag] is Dictionary else {}
		var roster: Variant=club.get("roster",[])
		if not roster is Array:
			continue
		for entry in roster:
			if entry is Dictionary and str(entry.get("id",""))==id:
				var tier:=clampi(int(club.get("tier",0)),0,2)
				return ["T3 PRO","T2 PRO","T1 PRO"][tier]
	var life: Dictionary=person.get("career_life",{}) if person.get("career_life",{}) is Dictionary else {}
	var tag:=str(life.get("club",""))
	if not tag.is_empty():
		var club: Dictionary=clubs.get(tag,{}) if clubs.get(tag,{}) is Dictionary else {}
		if not club.is_empty():
			return ["T3 PRO","T2 PRO","T1 PRO"][clampi(int(club.get("tier",0)),0,2)]
		# Older saves can have the career-life tag before market migration.
		for division in load("res://scripts/game_data.gd").scene_rosters(c):
			for candidate in division.get("teams",[]):
				if str(candidate.get("tag",""))==tag:
					var tier:=str(division.get("tier","T3")).to_upper()
					return tier+" PRO" if tier in ["T1","T2","T3"] else "T3 PRO"
	if not str(life.get("mix","")).is_empty():
		return "ACADEMY"
	return "FREE AGENT"

static func player_status_label(c: Dictionary,id: String,elo: int) -> String:
	return professional_label(c,id)

static func next_elo(elo: int) -> int:
	var current := level(elo)
	return int(LEVEL_MAX[current-1])+1 if current < 10 else ELITE_ELO

static func personality(id: String) -> String:
	var tone := Dialogue.style(id)
	return "TOXIC" if tone=="IMPULSIVE" else ("FRIENDLY" if tone in ["WARM","LOYAL","CALM"] else "SILENT")

# Friend requests are account-local. Matchmaking never trusts a UI toggle.
const STARTER_FRIENDS = ["npc_0000", "npc_0001", "npc_0002", "npc_0003"]
const FRIEND_LIMIT := 40
const REQUEST_LIMIT := 5
const REQUEST_PENDING_LIMIT := 20
const REQUEST_EXPIRY_DAYS := 14
const REQUEST_COOLDOWN := 5
const PARTY_COOLDOWN_MINUTES := 120

static func contact_profile(c: Dictionary, id: String) -> Dictionary:
	if id.begins_with("npc_alt_"):
		return Accounts.alias_record(c, id)
	return Accounts.owner(c, id)

static func _gap(c: Dictionary, p: Dictionary) -> int:
	return absi(int(c.get("elo", 650)) - int(p.get("elo", 650)))

# Legacy numeric accessor; real admission always checks both endpoints.
static func party_gap(c: Dictionary) -> int:
	return NPCParties.rating_gap(int(c.get("elo",650)))

static func party_rating_compatible(c: Dictionary,p: Dictionary) -> bool:
	return NPCParties.rating_compatible(int(c.get("elo",650)),int(p.get("elo",650)))

# Mixed-rank sessions are a rare social exception, not a way to reroll matchmaking.
# The account, friend and game day define a stable willingness roll across saves.
static func mixed_friend_day(c: Dictionary, s: Dictionary, id: String) -> bool:
	if not id in s["friends"] or _blocked(s,id):
		return false
	var bond := Dialogue.bond(s,id)
	var trust := int(bond["trust"])
	if trust < 65 or int(bond["tension"]) >= 40:
		return false
	var day := int(c.get("day",1))
	var since := int(s["friend_links"].get(id,{}).get("day",day))
	var shared := int(s["shared_matches"].get(id,{}).get("played",0))
	if shared < 5 and day-since < 14:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%s/%d/mixed-party-v1" % [Accounts.active_id(c),id,day]).hash()
	var friendship := Dialogue.friendship(c,s,id)
	var bonus := 0.0
	if friendship["active"]:
		bonus = [0.0,0.0,0.05,0.15,0.27][int(friendship["level"])]
	# Still a stable daily roll; even an old friend is not a permanent boost.
	return rng.randf() < minf(0.65,0.20 + float(trust-65)*0.005+bonus)

static func mixed_party(c: Dictionary, party: Array) -> bool:
	var low := int(c.get("elo",650))
	var high := low
	for raw in party:
		var p := contact_profile(c,str(raw))
		if p.is_empty():
			continue
		var elo := int(p.get("elo",650))
		low = mini(low,elo)
		high = maxi(high,elo)
	return not NPCParties.rating_compatible(low,high)

static func _blocked(s: Dictionary, id: String) -> bool:
	return id in s["blocked"] or Accounts.owner_id(id) in s["blocked"]

# One presence resolver for friends, profiles, party actions and invitations.
# Read the live registry directly to avoid a dependency cycle with FaceitWorld.
static func live_owners(c: Dictionary) -> Dictionary:
	var ids := {}
	for game in c.get("live_faceit",{}).get("active",[]):
		if not game is Dictionary:
			continue
		var lobby: Dictionary = game.get("lobby",{})
		for side in ["ours","theirs"]:
			for p in lobby.get(side,[]):
				if p is Dictionary:
					ids[Accounts.owner_id(str(p.get("id","")))]=true
	return ids

# Match-based scouting is private to the human career. Progress is stored
# separately from social counters so old match totals cannot reveal hidden stats.
const SCOUTING_FIELD := "faceit_scouting_v1"
const SCOUTING_DAILY_RETENTION := 0.9995
const SCOUTING_BASE_GAIN := 12.5 # 2.5x the former 5% per encounter.

static func season_reward(matches: int, rank: int, elo: int) -> String:
	if matches < 10:
		return "NO REWARD"
	if rank == 1:
		return "SEASON CHAMPION"
	if rank <= 10:
		return "TOP 10"
	if rank <= 100:
		return "TOP 100"
	if elo >= ELITE_ELO:
		return "ELITE VETERAN"
	return "SEASON PARTICIPANT"

static func _valid_duel_offer(offer: Variant) -> bool:
	if not offer is Dictionary: return false
	var expires: Variant=offer.get("expires")
	return (expires is int or expires is float) and is_finite(float(expires)) and float(expires)>0.0 and str(offer.get("mode","RIFLE")) in ["RIFLE","PISTOL","AWP"]

# This must not call social(): expiration is itself part of social normalization.
static func _mark_duel_outcome(c: Dictionary,id: String,outcome: String) -> void:
	var last: Variant=c.get("last_match",{})
	if not last is Dictionary or not last.get("incidents",[]) is Array: return
	for incident in last.get("incidents",[]):
		if not incident is Dictionary: continue
		var challenge: Variant=incident.get("duel_challenge",{})
		if challenge is Dictionary and str(challenge.get("id",""))==id and challenge.get("status","")=="ACCEPTED":
			challenge["status"]=outcome
