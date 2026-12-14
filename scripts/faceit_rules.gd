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

# Resolve the actual professional roster first. The contract/market roster is
# authoritative when present; career-life club tags are a migration fallback.
# This function never calls social(), so it is safe inside social-state repair.
static func current_team_friend_ids(c: Dictionary, id: String) -> Array:
	if id.is_empty() or id.begins_with("npc_alt_"):
		return []
	var tag := ""
	var own_blocked: Array = []
	var own_person: Dictionary = {}
	if id == "you":
		if not Accounts.has_account(c): return []
		var account: Dictionary=Accounts.state(c)["own"].get(Accounts.active_id(c),{})
		if str(account.get("account_uid","faceit_you_"+Accounts.active_id(c)))!="faceit_you_main": return []
		tag = str(c.get("pro_career",{}).get("contract",{}).get("tag",""))
		var initial_player_social: Variant = c.get("faceit_social",{})
		if initial_player_social is Dictionary and initial_player_social.get("blocked",[]) is Array:
			own_blocked = initial_player_social.get("blocked",[])
	else:
		own_person = Accounts.owner(c,id)
		if own_person.is_empty() or own_person.has("retired_day") or bool(own_person.get("faceit_no_account",false)):
			return []
		if not RankedContacts.original(own_person): return []
		tag = str(own_person.get("career_life",{}).get("club",""))
		var own_payload: Variant = own_person.get("faceit_account_payload",{})
		var own_social: Variant = own_payload.get("faceit_social",own_person.get("faceit_social",{})) if own_payload is Dictionary else own_person.get("faceit_social",{})
		if own_social is Dictionary and own_social.get("blocked",[]) is Array:
			own_blocked = own_social.get("blocked",[])
	var market: Variant = c.get("club_market",{})
	var clubs: Variant = market.get("clubs",{}) if market is Dictionary else {}
	var roster: Variant = []
	var roster_authoritative := false
	var self_in_roster := id == "you"
	if id == "you":
		if tag.is_empty():
			return []
		var player_club: Variant = clubs.get(tag,{}) if clubs is Dictionary else {}
		var player_roster: Variant = player_club.get("roster",[]) if player_club is Dictionary else []
		if player_club is Dictionary and player_club.has("roster") and player_roster is Array:
			roster = player_roster
			roster_authoritative = true
	else:
		# Search the market's real rosters first. Career-life club tags can lag
		# behind a transfer, while the contract ledger already knows the move.
		if clubs is Dictionary:
			for candidate_tag in clubs:
				var candidate_club: Variant = clubs[candidate_tag]
				var candidate_roster: Variant = candidate_club.get("roster",[]) if candidate_club is Dictionary else []
				if not candidate_roster is Array:
					continue
				for row in candidate_roster:
					if row is Dictionary and str(row.get("id","")) == id:
						tag = str(candidate_tag)
						roster = candidate_roster
						roster_authoritative = true
						self_in_roster = true
						break
				if roster_authoritative:
					break
		if not roster_authoritative and not tag.is_empty():
			var life_club: Variant = clubs.get(tag,{}) if clubs is Dictionary else {}
			var life_roster: Variant = life_club.get("roster",[]) if life_club is Dictionary else []
			if life_club is Dictionary and life_club.has("roster") and life_roster is Array:
				roster = life_roster
				roster_authoritative = true
				self_in_roster = false
			elif clubs is Dictionary and not clubs.is_empty():
				# A populated market with no matching roster entry means this
				# player has left the professional roster; ignore stale life tags.
				return []
	if tag.is_empty():
		return []
	var roster_ids: Array = []
	if roster_authoritative:
		for row in roster:
			if not row is Dictionary:
				continue
			var member_id := str(row.get("id",""))
			if member_id.is_empty():
				continue
			if member_id == id:
				self_in_roster = true
			elif not roster_ids.has(member_id):
				roster_ids.append(member_id)
	else:
		for candidate in c.get("faceit_players",[]):
			if not candidate is Dictionary:
				continue
			var member_id := str(candidate.get("id",""))
			if member_id.is_empty() or str(candidate.get("career_life",{}).get("club","")) != tag:
				continue
			if member_id == id:
				self_in_roster = true
			elif not roster_ids.has(member_id):
				roster_ids.append(member_id)
	if id != "you" and not self_in_roster:
		return []
	var human_tag := str(c.get("pro_career",{}).get("contract",{}).get("tag",""))
	if id != "you" and human_tag == tag and not roster_ids.has("you"):
		roster_ids.append("you")
	var player_social: Variant = c.get("faceit_social",{})
	var player_blocked: Array = player_social.get("blocked",[]) if player_social is Dictionary and player_social.get("blocked",[]) is Array else []
	var out: Array = []
	for member_id in roster_ids:
		if member_id == id or member_id.is_empty():
			continue
		if member_id in own_blocked or Accounts.owner_id(member_id) in own_blocked:
			continue
		if member_id == "you":
			if not Accounts.has_account(c): continue
			var account: Dictionary=Accounts.state(c)["own"].get(Accounts.active_id(c),{})
			if str(account.get("account_uid","faceit_you_"+Accounts.active_id(c)))!="faceit_you_main": continue
			if id in player_blocked or Accounts.owner_id(id) in player_blocked:
				continue
			out.append("you")
			continue
		var member := Accounts.owner(c,member_id)
		if member.is_empty() or member.has("retired_day") or bool(member.get("faceit_no_account",false)):
			continue
		if not RankedContacts.original(member): continue
		var member_payload: Variant = member.get("faceit_account_payload",{})
		var member_social: Variant = member_payload.get("faceit_social",member.get("faceit_social",{})) if member_payload is Dictionary else member.get("faceit_social",{})
		var member_blocked: Array = member_social.get("blocked",[]) if member_social is Dictionary and member_social.get("blocked",[]) is Array else []
		if id in member_blocked or Accounts.owner_id(id) in member_blocked:
			continue
		out.append(member_id)
	out.sort()
	return out

static func _current_team_mate(c: Dictionary, id: String) -> bool:
	return id != "you" and current_team_friend_ids(c,"you").has(id)

# A former teammate can be unfriended or blocked. Remove the reciprocal
# account-scoped team snapshot too, so the NPC does not keep showing "you".
static func _remove_reciprocal_team_friend(c: Dictionary, id: String) -> void:
	if id.is_empty() or id == "you" or id.begins_with("npc_alt_"):
		return
	var person := Accounts.owner(c,id)
	if person.is_empty():
		return
	var payload: Variant = person.get("faceit_account_payload",{})
	var raw_social: Variant = payload.get("faceit_social",person.get("faceit_social",{})) if payload is Dictionary else person.get("faceit_social",{})
	var social: Dictionary = raw_social.duplicate(true) if raw_social is Dictionary else {}
	var team_friends: Variant = social.get("team_friends",[])
	if team_friends is Array:
		team_friends.erase("you")
	var friends: Variant = social.get("friends",[])
	if friends is Array:
		friends.erase("you")
	var links: Variant = social.get("friend_links",{})
	if links is Dictionary:
		links.erase("you")
	if payload is Dictionary and not payload.is_empty():
		payload["faceit_social"] = social
		person["faceit_account_payload"] = payload
	else:
		person["faceit_social"] = social

static func _friend_reason(c: Dictionary, s: Dictionary, id: String) -> String:
	if c.get("npc_generations", {}).get("retired", {}).has(Accounts.owner_id(id)):
		return "RETIRED"
	var p := contact_profile(c, id)
	if id == "you" or p.is_empty():
		return "PLAYER NOT FOUND"
	if bool(Accounts.owner(c,id).get("faceit_no_account",false)): return "NO FACEIT ACCOUNT"
	if _blocked(s, id) or id in s["muted"]:
		return "COMMUNICATION RESTRICTED"
	if id in s["friends"] or id in s.get("team_friends",[]) or _current_team_mate(c,id):
		return "ALREADY FRIENDS"
	if s["friends"].size() >= FRIEND_LIMIT:
		return "FRIEND LIST FULL"
	return ""

# The NPC judges public results and personal encounters, not hidden player OVR.
# Memories decay, whereas established friendship is not tied to current Elo.
static func _memory(c: Dictionary, s: Dictionary, id: String) -> float:
	var m: Dictionary = s["impressions"].get(id,{})
	var age := maxi(0,int(c.get("day",1))-int(m.get("day",1)))
	return float(m.get("impact",0.0)) * pow(0.94,float(age))

# Party decisions remember both teammates and opponents, including a weak
# negative impression when an opponent previously had a rough match.
static func _party_memory(c: Dictionary,s: Dictionary,id: String) -> float:
	var m: Dictionary=s["impressions"].get(id,{})
	var day := int(m.get("party_day",m.get("day",1)))
	var age := maxi(0,int(c.get("day",1))-day)
	# Keep a match impression recognizable for several weeks without letting it dominate.
	return float(m.get("party_impact",m.get("impact",0.0)))*pow(0.975,float(age))

static func _interest(c: Dictionary,s: Dictionary,id: String,encounter_weight: float = 0.42,quality_weight: float = 0.15,familiarity_weight: float = 1.0,party_memory: bool = false) -> float:
	var p := contact_profile(c,id)
	if p.is_empty():
		return 0.0
	var record: Dictionary = s["shared_matches"].get(id,{})
	var played := int(record.get("played",0))
	var rivals := int(s["rivals"].get(id,{}).get("played",0))
	var dm_days := int(s.get("dm_encounters",{}).get(id,{}).get("days",0))
	var known: bool = played+rivals > 0 or dm_days>=2
	var traits := Dialogue.traits(id)
	var bond := Dialogue.bond(s,id)
	var gap := _gap(c,p)
	var upward := maxi(0,int(p.get("elo",650))-int(c.get("elo",650)))
	var personality_factor := 0.07 if personality(id) == "FRIENDLY" else (-0.08 if personality(id) == "TOXIC" else 0.0)
	var sociability := (float(traits["sociability"])-50.0)*0.0025
	var avg := float(record.get("our_rating_sum",0.0))/maxf(1.0,float(record.get("our_rated",0))) if int(record.get("our_rated",0)) > 0 else 1.0
	var recent := _party_memory(c,s,id) if party_memory else _memory(c,s,id)
	var trust := (float(bond["trust"])-40.0)*0.004
	var chemistry := float(bond["chemistry"])*0.002
	var tension := float(bond["tension"])*0.007
	var affinity := float(s["relationships"].get(id,0))*0.012
	var familiarity := minf(0.20,log(1.0+float(played))*0.095 + minf(0.06,float(rivals)*0.02)+minf(0.06,float(dm_days)*0.012))*familiarity_weight
	var quality := clampf((avg-1.0)*quality_weight,-0.12,0.12)
	var authority := Respect.score(c,{},-1,true)
	var chance := 0.11 + personality_factor + sociability + familiarity + trust + chemistry + affinity + quality + recent*encounter_weight - tension + Respect.party_bonus(authority)
	if Special.is_identity(Accounts.owner_id(id)): chance*=Special.party_factor(float(bond["trust"]),float(bond["tension"]))
	# Cold requests are possible, but an elite stranger has no reason to add
	# a rookie. A remarkable actual encounter can change that, even across ranks.
	if not known:
		return clampf((chance*0.42)*exp(-float(maxi(0,gap-100))/(420.0+authority*7.0)),0.0,0.12+authority*0.0015) if gap < 1200 or authority>=65.0 else 0.0
	var memory_scale := clampf(encounter_weight/0.42,0.0,1.0)
	var distance := exp(-float(maxi(0,gap-180))/(750.0+maxf(0.0,recent)*850.0*memory_scale))
	var ambition := float(traits["ambition"])/100.0
	var selectivity := 1.0-clampf(float(upward)/3500.0,0.0,0.8)*ambition*0.35
	return clampf(chance*distance*selectivity,0.0,0.94)

static func friend_interest(c: Dictionary,id: String) -> float:
	var s := social(c)
	if not _friend_reason(c,s,id).is_empty():
		return 0.0
	return _interest(c,s,id)

static func impression_label(c: Dictionary,id: String) -> String:
	var s := social(c)
	var m: Dictionary = s["impressions"].get(id,{})
	var value := _memory(c,s,id)
	if value >= 0.20 and not m.is_empty():
		return str(m.get("reason","MADE A GOOD IMPRESSION"))
	if value <= -0.25:
		return "BAD MATCH IMPRESSION"
	var played := int(s["shared_matches"].get(id,{}).get("played",0))
	if played > 0:
		return "REMEMBERS YOUR GAMES"
	if int(s["rivals"].get(id,{}).get("played",0)) > 0:
		return "RECOGNIZES YOU FROM A MATCH"
	if int(s.get("dm_encounters",{}).get(id,{}).get("days",0))>=2:
		return "RESPECTS YOU AS AN OPPONENT"
	return "DOES NOT KNOW YOU YET"

static func _request_outcome(c: Dictionary, s: Dictionary, id: String, request: Dictionary) -> bool:
	if not _friend_reason(c,s,id).is_empty():
		return false
	var chance := float(request.get("chance",_interest(c,s,id)))
	return float(request.get("roll",1.0)) < chance

# Read actual round events once; scoreboard totals are normalized by rounds.
static func match_impression(c: Dictionary,result: Dictionary) -> Dictionary:
	var board: Array = result.get("scoreboard",[])
	var row: Dictionary = {}
	var own_index := 0
	for i in range(board.size()):
		if str(board[i].get("id","")) == "you":
			row = board[i]
			own_index = i
			break
	var lobby: Dictionary = result.get("lobby",{})
	var rating := float(result.get("player_rating",row.get("rating",1.0)))
	var rounds := maxf(1.0,float(result.get("rounds",[]).size()))
	var trades := 0
	var clutches := 0
	var opens := 0
	var duel_wins := {}
	for round_entry in result.get("rounds",[]):
		var first_kill := true
		for e in round_entry.get("events",[]):
			var kind := str(e.get("type",""))
			var actor := int(e.get("actor",-1))
			if kind == "kill":
				if actor == own_index:
					opens += int(first_kill)
					trades += int(bool(e.get("trade",false)))
					var target := int(e.get("target",-1))
					if target >= 0 and target < board.size():
						var id := str(board[target].get("id",""))
						duel_wins[id] = int(duel_wins.get(id,0))+1
				first_kill = false
			elif kind == "clutch" and actor == own_index:
				clutches += 1
	var assists := float(row.get("assists",0))/rounds
	var kast := float(row.get("kas",0))/rounds if row.has("kas") else 0.65
	var own_elo := int(c.get("elo",650))
	for player in lobby.get("ours",[]):
		if str(player.get("id","")) == "you":
			own_elo = int(player.get("elo",own_elo))
			break
	var opposition := float(lobby.get("enemy_avg",own_elo))
	var difficulty := clampf((opposition-float(own_elo))/900.0,-0.35,0.45)
	var modern:=RatingV2.version_of(row)==RatingV2.CURRENT
	var extra_context:=clampf((kast-0.65)*0.50,-0.18,0.18)+minf(0.16,assists*0.4)+minf(0.18,float(trades)*0.035)+minf(0.24,float(clutches)*0.12)+minf(0.12,float(opens)*0.025)
	# V2 already includes those actions, so avoid amplifying the same events twice.
	var impact := (rating-1.0)+(extra_context*0.5 if modern else extra_context)
	var strong_rating:=1.25 if modern else 1.15
	if rating >= strong_rating:
		impact += difficulty*0.40
	if bool(result.get("won",false)):
		impact += 0.07
	if not board.is_empty() and int(result.get("mvp_index",-1)) == own_index and rating >= strong_rating:
		impact += 0.10
	var reason := "MADE A GOOD IMPRESSION"
	if clutches > 0:
		reason = "REMEMBERS YOUR CLUTCH"
	elif assists >= 0.20 or trades >= 3:
		reason = "LIKED YOUR TEAMPLAY"
	elif rating >= (1.46 if modern else 1.35):
		reason = "IMPRESSED BY YOUR PERFORMANCE"
	elif opens >= 3:
		reason = "LIKED YOUR OPENING DUELS"
	return {"impact":clampf(impact,-0.8,1.25),"reason":reason,"rating":rating,"duel_wins":duel_wins}

static func _remember(c: Dictionary,s: Dictionary,id: String,impression: Dictionary,reaction: Dictionary,rival: bool = false) -> void:
	var impact := float(impression["impact"])
	var reason := str(impression["reason"])
	var conflict: bool = bool(reaction.get("role_conflict",false)) and float(reaction.get("stress",0.0)) > 2.0
	if conflict:
		impact -= 0.50 + float(Dialogue.traits(id)["ambition"])*0.002
		reason = "BAD MATCH IMPRESSION"
	var previous_party := _party_memory(c,s,id)
	if rival:
		var duels := int(impression["duel_wins"].get(id,0))
		if impact < 0.40 and duels < 3:
			# Keep opponent disappointment for party decisions only. Friend
			# requests and the wider social graph retain their old positive-only rule.
			var rough := minf(0.0,impact)
			var party_row: Dictionary=s["impressions"].get(id,{})
			party_row["party_day"]=int(c.get("day",1))
			party_row["party_impact"]=clampf(rough*0.55+previous_party*0.40,-0.45,0.45)
			party_row["party_reason"]="BAD OPPONENT IMPRESSION" if rough<=-0.12 else "NEUTRAL OPPONENT IMPRESSION"
			s["impressions"][id]=party_row
			return
		impact = impact*0.72 + minf(0.22,float(duels)*0.045)
		reason = "RESPECTS YOU AS AN OPPONENT"
	var previous := _memory(c,s,id)
	var combined := clampf(impact*0.75+previous*0.40,-0.8,1.25)
	var combined_party := clampf(impact*0.75+previous_party*0.40,-0.8,1.25)
	s["impressions"][id] = {"day":int(c.get("day",1)),"impact":combined,"reason":reason,"last_rating":impression["rating"],"party_day":int(c.get("day",1)),"party_impact":combined_party,"party_reason":reason}
	if not rival and not conflict and impact >= 0.45:
		Dialogue.adjust(s,id,roundi(minf(6.0,impact*5.0)),2,0)

static func _resolve_requests(c: Dictionary, s: Dictionary, day: int) -> void:
	var requests: Dictionary = s["friend_requests"]
	for key in requests.keys():
		var id := str(key)
		var r = requests[id]
		if not r is Dictionary:
			requests.erase(id)
			continue
		if _blocked(s,id):
			requests.erase(id)
			continue
		if not r.has("direction"):
			r["direction"] = "IN" if r.get("status","")=="INCOMING" or (not r.has("due_minute") and r.has("reason")) else "OUT"
		if r.get("status","")=="PENDING" and day>=int(r.get("expires",int(r.get("sent",day))+REQUEST_EXPIRY_DAYS)):
			r["status"] = "EXPIRED"
			r["resolved"] = day
			s["friend_cooldown"][id] = day+REQUEST_COOLDOWN
			continue
		if str(r.get("status","")) == "PENDING" and (Dialogue.minute(c) >= int(r["due_minute"]) if r.has("due_minute") else day >= int(r.get("due", day+1))):
			# Friend requests are asynchronous: wait until the NPC can check messages.
			var person := Accounts.owner(c,id)
			if person.is_empty():
				continue
			var now := Dialogue.minute(c)
			var status := Activity.routine_status(c,person,day,int(c.get("calendar",{}).get("minute",int(s["queue_hour"])*60)))
			if status!="ONLINE" or live_owners(c).has(Accounts.owner_id(id)):
				continue
			if not Dialogue.Policy.has_attention(id,now,Dialogue.bond(s,id),inbox_context(c,s,id)):
				continue
			r["read_minute"] = now
			var accepted := _request_outcome(c,s,id,r)
			r["status"] = "ACCEPTED" if accepted else "DECLINED"
			r["resolved"] = day
			if accepted:
				s["friends"].append(id)
				s["friend_links"][id] = Dialogue.new_friend_link(c,s,id,"REQUEST")
				s["legacy_contacts"].erase(id)
				Dialogue.emit(c,s,id,"ADD","FRIEND")
			else:
				s["friend_cooldown"][id] = day + REQUEST_COOLDOWN
		elif str(r.get("status","")) == "INCOMING" and day >= int(r.get("due",day+1)):
			r["status"] = "EXPIRED"
			r["resolved"] = day
			s["friend_cooldown"][id] = day + 7
		elif str(r.get("status","")) not in ["PENDING","INCOMING"] and day - int(r.get("resolved",day)) > 30:
			requests.erase(id)

static func _migrate_friends(c: Dictionary, s: Dictionary) -> void:
	if bool(s.get("friendship_v2",false)):
		return
	# Old instant-add links lack consent. Keep childhood friends on main,
	# and genuinely established contacts; archive all other links without
	# erasing match history, chat, trust, blocks or account progress.
	var kept: Array = []
	var removed: Array = []
	for raw in s["friends"]:
		var id := str(raw)
		if id in kept or id == "you" or _blocked(s,id):
			continue
		var shared := int(s["shared_matches"].get(id,{}).get("played",0))
		var p := contact_profile(c,id)
		var starter: bool = id in STARTER_FRIENDS and Accounts.active_id(c) == "main" and RankedContacts.original(p)
		if starter or (not p.is_empty() and shared >= 3 and int(Dialogue.bond(s,id)["trust"]) >= 45 and _gap(c,p) <= 900):
			kept.append(id)
		else:
			removed.append(id)
	s["friends"] = kept
	for id in kept:
		s["friend_links"][id] = {"day":1 if id in STARTER_FRIENDS else int(c.get("day",1)),"source":"STARTER" if id in STARTER_FRIENDS else "ESTABLISHED","matches_at_start":0,"contact_days":0,"last_positive_day":-1}
	s["legacy_contacts"] = removed
	# Legacy incoming invitations could grant instant friendship. Drop them.
	s["invites"] = []
	s["invite_expiry"] = {}
	s["friendship_v2"] = true

static func friend_request_reason(c: Dictionary, id: String) -> String:
	var s := social(c)
	var reason := _friend_reason(c,s,id)
	if not reason.is_empty():
		return reason
	var r: Dictionary = s["friend_requests"].get(id,{})
	if str(r.get("status","")) in ["PENDING","INCOMING"]:
		return "REQUEST ALREADY OPEN"
	if int(c.get("day",1)) < int(s["friend_cooldown"].get(id,0)):
		return "REQUEST COOLDOWN"
	var pending := 0
	for entry in s["friend_requests"].values():
		pending += int(entry.get("status","") == "PENDING")
	if pending >= REQUEST_PENDING_LIMIT:
		return "PENDING REQUEST LIMIT"
	if int(s["request_count"]) >= REQUEST_LIMIT:
		return "DAILY REQUEST LIMIT"
	return ""

static func friend_accept_reason(c: Dictionary, id: String) -> String:
	return _friend_reason(c,social(c),id)

static func request_rows(s: Dictionary,direction: String) -> Array:
	var rows: Array = []
	for id in s["friend_requests"]:
		var entry: Dictionary = s["friend_requests"][id]
		if str(entry.get("direction","OUT"))!=direction:
			continue
		var row := entry.duplicate()
		row["id"]=str(id)
		rows.append(row)
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var open_a: bool = a.get("status","") in ["PENDING","INCOMING"]
		var open_b: bool = b.get("status","") in ["PENDING","INCOMING"]
		if open_a!=open_b:
			return open_a
		return int(a.get("sent_minute",int(a.get("sent",0))*1440))>int(b.get("sent_minute",int(b.get("sent",0))*1440)))
	return rows

static func friend_status(c: Dictionary, id: String) -> String:
	var s := social(c)
	if id in s["friends"] or (_current_team_mate(c,id) and not _blocked(s,id)):
		return "FRIEND"
	return str(s["friend_requests"].get(id,{}).get("status",""))

static func request_friend(c: Dictionary, id: String) -> String:
	var reason := friend_request_reason(c,id)
	if not reason.is_empty():
		return reason
	var s := social(c)
	var day := int(c.get("day",1))
	var key := "%s/%s/%d" % [Accounts.active_id(c),id,day]
	var roll := float(posmod(key.hash(),10000))/10000.0
	var chance := _interest(c,s,id)
	var wait := 20 + posmod((key+"/wait").hash(),161)
	var due := Dialogue.minute(c)+wait
	s["friend_requests"][id] = {"status":"PENDING","direction":"OUT","sent":day,"sent_minute":Dialogue.minute(c),"expires":day+REQUEST_EXPIRY_DAYS,"due":floori(float(due)/1440.0)+1,"due_minute":due,"roll":roll,"chance":chance}
	s["request_count"] = int(s["request_count"])+1
	return "FRIEND REQUEST SENT"

static func respond_friend(c: Dictionary, id: String, accept: bool) -> bool:
	var s := social(c)
	var r: Dictionary = s["friend_requests"].get(id,{})
	if r.get("status","") != "INCOMING":
		return false
	if accept and not _friend_reason(c,s,id).is_empty():
		return false
	r["status"] = "ACCEPTED" if accept else "DECLINED"
	r["resolved"] = int(c.get("day",1))
	if accept:
		s["friends"].append(id)
		s["friend_links"][id] = Dialogue.new_friend_link(c,s,id,"INCOMING")
		s["legacy_contacts"].erase(id)
		Dialogue.emit(c,s,id,"ADD","FRIEND")
	else:
		s["friend_cooldown"][id] = int(c.get("day",1))+REQUEST_COOLDOWN
	return true

static func cancel_friend(c: Dictionary, id: String) -> bool:
	var s := social(c)
	var r: Dictionary = s["friend_requests"].get(id,{})
	if r.get("status","") != "PENDING":
		return false
	r["status"] = "CANCELLED"
	r["resolved"] = int(c.get("day",1))
	s["friend_cooldown"][id] = int(c.get("day",1))+7
	return true

# A paid agreement already contains consent for the agreed account. Do
# not grant friendship or bypass admission, availability or moderation.
static func paid_partner(c: Dictionary,id: String) -> bool:
	var contract: Dictionary=c.get("darknet_service",{}).get("active",{})
	if contract.is_empty() or id.is_empty() or str(contract.get("helper",""))!=Accounts.owner_id(id) or Accounts.active_id(c)!=str(contract.get("slot","")) or id!=str(contract.get("helper_account","")) or int(c.get("day",1))>int(contract.get("deadline",0)) or int(contract.get("ready_day",0))>0: return false
	var service=load("res://scripts/darknet_service.gd")
	return bool(service._partner_valid(c,contract))

static func party_reason(c: Dictionary, id: String, incoming: bool = false, social_view: Dictionary = {}) -> String:
	if bool(Accounts.owner(c,id).get("faceit_no_account",false)):
		return "NO FACEIT ACCOUNT"
	if c.get("npc_generations", {}).get("retired", {}).has(Accounts.owner_id(id)):
		return "RETIRED"
	var reservation := Activity.commitment_for(c,id,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",queue_hour(c)*60)))
	if not reservation.is_empty():
		return reservation
	var s := social(c) if social_view.is_empty() else social_view
	var p := contact_profile(c,id)
	# The paid agreement is not a permanent friend or a rating exception.
	var contracted:=paid_partner(c,id)
	var guest: bool = contracted or Dialogue.minute(c) < int(s["requeue_until"].get(id,0)) or (incoming and id in s["invites"] and int(s["requeue_offers"].get(id,-1)) == int(c.get("day",1)))
	if id == "you" or p.is_empty() or _blocked(s,id) or (not id in s["friends"] and not guest):
		return "NOT AN ACCEPTED FRIEND"
	if contracted and (not party_rating_compatible(c,p) or absi(int(c.get("elo",650))-int(p.get("elo",650)))>DarknetDuo.MAX_GAP):
		return "PARTY ELO GAP TOO LARGE"
	if not party_rating_compatible(c,p) and not _current_team_mate(c,id) and not mixed_friend_day(c,s,id):
		return "PARTY ELO GAP TOO LARGE"
	var bond := Dialogue.bond(s,id)
	if int(bond["trust"]) <= 20 or int(bond["tension"]) >= 80:
		return "RELATIONSHIP STRAINED"
	return ""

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

static func presence(c: Dictionary, id: String, party: Array = [], live: Variant = null) -> String:
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",queue_hour(c)*60))
	var person := Accounts.owner(c,id)
	if person.is_empty():
		return "OFFLINE"
	if bool(person.get("faceit_no_account",false)): return "OFFLINE"
	if person.has("retired_day") or c.get("npc_generations",{}).get("retired",{}).has(Accounts.owner_id(id)):
		return "RETIRED"
	if Moderation.banned(c,id,day):
		return "BANNED"
	if Injuries.blocked(person,day): return "INJURED"
	var playing = live_owners(c) if live==null else live
	if playing.has(Accounts.owner_id(id)):
		return "IN MATCH"
	var human_status := SharedQueue.human_status(c,id)
	if not human_status.is_empty(): return human_status
	var reservation := Activity.commitment(c,person,day,minute)
	if not reservation.is_empty():
		return "PLAYER BUSY" if reservation!="INJURED" and Accounts.owner_id(id)!=id else reservation
	var status := Activity.public_status_for(c,id,person,day,minute,true)
	# The activity schedule is authoritative; do not hide eligible players with a second random filter.
	if status=="ONLINE":
		if id in party: return "PARTY"
		if SharedQueue.queued(c,id): return SharedQueue.STATUS
	return status

# Account-facing status projection. Keep the actual person schedule and
# admission rules in presence(); hiding the reason must never allow an
# unavailable person to queue. Exact match and queue slots are observable.
# Party-only explanation. Never expose a person's private routine to the public
# profile or change eligibility in the shared ranked queue.
static func _party_offline_window(c: Dictionary,id: String) -> Dictionary:
	var p := Accounts.owner(c,id)
	if p.is_empty(): return {}
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",queue_hour(c)*60))
	if Activity.Athlete.is_athlete(p): return {}
	if Activity.personal_day_off(p,day): return {"reason":"DAY OFF"}
	if Activity.LifePhase.event_busy(p,day,minute): return {"reason":"PERSONAL"}
	if Activity._personal_errand(p,day,minute):
		var span := Activity.errand_window(p,day)
		var end := span.y if minute>=span.x and minute<span.y else Activity.errand_window(p,day-1).y-1440
		return {"reason":"ERRAND","end":end}
	for evening in [false,true]:
		var meal := Activity.meal_window(p,day,evening)
		if minute>=meal.x and minute<meal.y: return {"reason":"MEAL","end":meal.y}
	if not Activity.scheduled_at(p,day,minute): return {"reason":"SCHEDULE"}
	return {}

# A short absence keeps the existing party seat, not a match reservation.
# Forecast only an actual known boundary; never invent a return for sleep,
# work, injuries, long errands, or an unknown offline state.
static func party_break(c: Dictionary,id: String,status: String) -> Dictionary:
	var day := int(c.get("day",1))
	var minute := int(c.get("calendar",{}).get("minute",queue_hour(c)*60))
	var now := SharedQueue.stamp(day,minute)
	if status not in ["ON BREAK","OFFLINE"] or not party_reason(c,id).is_empty(): return {}
	if status=="ON BREAK":
		var until := int(Activity.ledger(Accounts.owner(c,id)).get("until",0))
		return {"reason":"REST","until":until} if until>now else {}
	if status!="OFFLINE": return {}
	var absence := _party_offline_window(c,id)
	var end := int(absence.get("end",-1))
	if end<=minute or end-minute>30 or end>=1440: return {}
	if not Activity.can_account(c,id,day,end): return {}
	return {"reason":str(absence["reason"]),"until":SharedQueue.stamp(day,end)}

static func party_absence_label(reason: String,ru: bool) -> String:
	match reason:
		"MEAL": return "Ушёл поесть" if ru else "Meal break"
		"ERRAND": return "Ненадолго по делам" if ru else "Personal errand"
		"REST": return "Перерыв после игры" if ru else "Match break"
		"DAY OFF": return "Сегодня отдыхает" if ru else "Day off"
		"PERSONAL": return "Личные дела" if ru else "Personal plans"
		"SCHEDULE": return "Закончил игровую сессию" if ru else "Gaming session ended"
		_: return "Отошёл" if ru else "Away"

static func party_departure_label(c: Dictionary,id: String,status: String,ru: bool) -> String:
	if status=="OFFLINE": return party_absence_label(str(_party_offline_window(c,id).get("reason","")),ru)
	var labels := {
		"SLEEPING":["Пошёл спать","Went to sleep"],
		"AT SCHOOL":["Учёба","School"],
		"AT WORK":["Работа","Work"],
		"TEAM PRACTICE":["Командная тренировка","Team practice"],
		"TRAINING":["Личная тренировка","Training"],
		"STREAMING":["Начал стрим","Started streaming"],
		"RECOVERING":["Нужно восстановиться","Needs recovery"],
		"DEATHMATCH":["Играет Deathmatch","Playing Deathmatch"],
		"AIM DUEL":["Ушёл на AIM","Playing AIM"],
		"INJURED":["Травма","Injury"],
		"BANNED":["Блокировка FACEIT","FACEIT suspension"],
		"RETIRED":["Недоступен","Unavailable"],
		"IN TOURNAMENT":["Турнир","Tournament"],
		"TEAM MATCH DAY":["Командный матч","Team match"],
		"PREPARING FOR TOURNAMENT":["Подготовка к турниру","Tournament preparation"],
		"IN MATCH":["Уже в матче","Already in a match"]
	}
	var row: Array = labels.get(status,["Больше не может продолжать","No longer available"])
	return str(row[0 if ru else 1])

# A caller may share an initially empty context for one synchronous read pass.
# Never retain it across a world step, account transfer or UI interaction.
static func public_presence(c: Dictionary,id: String,status: String,context: Variant=null) -> String:
	if id=="you": return status
	if status=="IN MATCH":
		if context is Dictionary:
			if not context.has("match_slots"):
				var slots: Dictionary={}
				for game in c.get("live_faceit",{}).get("active",[]):
					if not game is Dictionary or bool(game.get("finished",false)): continue
					var lobby: Variant=game.get("lobby")
					if not lobby is Dictionary: continue
					var stamps: Variant=lobby.get("_identity_at_start")
					if not stamps is Dictionary: continue
					for key in stamps:
						var stamp: Variant=stamps[key]
						if not stamp is Dictionary or stamp.get("slot")!=key: continue
						if not slots.has(key): slots[key]=[]
						slots[key].append(stamp.get("account_uid"))
				context["match_slots"]=slots
			var account:=contact_profile(c,id)
			var uid:=str(account.get("account_uid",id)) if id.begins_with("npc_alt_") else str(account.get("faceit_account_uid","faceit_primary_"+id))
			return "IN MATCH" if not account.is_empty() and uid in context["match_slots"].get(id,[]) else "OFFLINE"
		for game in c.get("live_faceit",{}).get("active",[]):
			if not game is Dictionary or bool(game.get("finished",false)): continue
			var lobby: Variant=game.get("lobby")
			if not lobby is Dictionary: continue
			var stamps: Variant=lobby.get("_identity_at_start")
			if not stamps is Dictionary or not stamps.get(id) is Dictionary: continue
			var row: Dictionary=stamps[id]
			var account := contact_profile(c,id)
			var uid := str(account.get("account_uid",id)) if id.begins_with("npc_alt_") else str(account.get("faceit_account_uid","faceit_primary_"+id))
			if not account.is_empty() and row.get("slot")==id and row.get("account_uid")==uid: return "IN MATCH"
		return "OFFLINE"
	if status in ["ONLINE","OFFLINE","BANNED","PARTY"]: return status
	if status==SharedQueue.STATUS: return status if SharedQueue.queued(c,id) else "OFFLINE"
	# Injury, profession, sleep, training and personal schedule are not
	# necessarily public FACEIT information.
	var profile := contact_profile(c,id)
	if not id.begins_with("npc_alt_"):
		var links=load("res://scripts/link_faceit_connections.gd")
		var verification: Variant=null
		if context is Dictionary:
			if not context.has("verification"): context["verification"]=links.visibility_snapshot(c)
			verification=context["verification"]
		if links.person_fields_visible(c,profile,"you",verification): return status
	return "OFFLINE"

static func public_presence_detail(c: Dictionary,id: String,status: String) -> String:
	return presence_detail(c,id,public_presence(c,id,status))

static func presence_detail(c: Dictionary, id: String, status: String) -> String:
	var day := int(c.get("day",1))
	if status=="INJURED":
		var injury := Injuries.episode(Injuries.condition(Accounts.owner(c,id)))
		if not injury.is_empty(): return "%dd" % maxi(0,int(injury["leave_until"])-day)
	if status=="IN TOURNAMENT" or status=="PREPARING FOR TOURNAMENT":
		var person := Accounts.owner(c,id)
		var event_day := day+1 if status=="PREPARING FOR TOURNAMENT" else day
		return Activity.tournament(c,person,event_day)
	if status==SharedQueue.STATUS:
		var minute := int(c.get("calendar",{}).get("minute",queue_hour(c)*60))
		return "%d′" % SharedQueue.waiting(c,id,SharedQueue.stamp(day,minute))
	if status=="ON BREAK":
		var person := Accounts.owner(c,id)
		var until := int(Activity.ledger(person)["until"])
		return "%02d:%02d" % [floori(float(posmod(until,1440))/60.0),posmod(until,60)]
	return ""

static func availability_reason(c: Dictionary, id: String, live: Variant=null) -> String:
	var status := presence(c,id,[],live)
	return "" if status in ["ONLINE",SharedQueue.STATUS] else status

static func can_message_in(c: Dictionary,s: Dictionary,id: String) -> bool:
	return Accounts.signed_in(c) and not bool(Accounts.owner(c,id).get("faceit_no_account",false)) and not contact_profile(c,id).is_empty() and not _blocked(s,id) and Dialogue.can_write(s,id)

static func can_message(c: Dictionary,id: String) -> bool:
	if not Accounts.signed_in(c): return false
	return can_message_in(c,social(c),id)

static func message_suggestions(c: Dictionary,id: String,language: String,party: Array = []) -> Array:
	if not can_message(c,id):
		return []
	return Dialogue.suggestions(c,social(c),id,presence(c,id,party),Respect.score(c,{},-1,true),language)

# A chat invitation goes through the same admission/consent model as the
# normal invite button. Temporary guest permission is rolled back on failure.
static func chat_party(c: Dictionary,id: String,party: Array) -> String:
	if not can_message(c,id):
		return "COMMUNICATION RESTRICTED"
	if id in party:
		return "ALREADY IN PARTY"
	var status := presence(c,id)
	if status not in ["ONLINE",SharedQueue.STATUS]:
		return status
	if party.size()>=PARTY_LIMIT:
		return "PARTY FULL"
	var s := social(c)
	var cold: bool = not id in s["friends"] and not s["requeue_until"].has(id)
	var candidate := party.duplicate()
	candidate.append(id)
	if cold:
		s["requeue_until"][id] = Dialogue.minute(c)+180
	var reason := validate_party(c,candidate)
	if reason.is_empty():
		reason = request_party(c,id,true,false,false,cold)
	if reason=="PARTY INVITATION ACCEPTED":
		SharedQueue.leave(c,id,Dialogue.minute(c))
		party.append(id)
		s["invites"].erase(id)
		s["invite_expiry"].erase(id)
		s["requeue_offers"].erase(id)
		return reason
	if cold:
		s["requeue_until"].erase(id)
	return reason

static func inbox_context(c: Dictionary,s: Dictionary,id: String) -> Dictionary:
	var target := contact_profile(c,id)
	var traits := Dialogue.traits(id)
	var encounters := int(s["shared_matches"].get(id,{}).get("played",0))+int(s["rivals"].get(id,{}).get("played",0))
	var public_alias := Accounts.owner_id(id)!=id
	var kind := Activity.category(target) if not public_alias else ""
	var friendship := Dialogue.friendship(c,s,id)
	var context: Dictionary={"friend":id in s["friends"],"friend_level":int(friendship["level"]),"friend_active":bool(friendship["active"]),"target_respect":Respect.score(c,target,-1,true),"authority":Respect.score(c,{},-1,true),"sender_elo":int(c.get("elo",650)),"target_elo":int(target.get("elo",650)),"encounters":encounters,"professional":kind in ["T1","T2","T3"],"patience":traits["patience"],"sociability":traits["sociability"],"sender_account":Accounts.active_id(c)}
	# Only the selected public FACEIT account, never the owner's other slots.
	if not target.is_empty():
		context["dialogue_account_facts"]={"ELO":int(target.get("elo",650)),"MATCHES":int(target.get("matches",0))}
	var pair:=Communication.pair(c,{"id":"you","name":Accounts.nickname(c),"account_id":Accounts.active_id(c)},target)
	if not pair.is_empty(): context[Communication.STAMP]=pair
	return context

# The inbox uses the active account's real relationship and current presence.
static func tick_dialogue(c: Dictionary,party: Array = []) -> bool:
	var s := social(c)
	if not Accounts.signed_in(c): return false
	# Resolve the live-room owner set lazily, once per synchronous dialogue tick.
	var snapshot: Dictionary={}
	return Dialogue.tick(c,s,func(id: String) -> String:
		if not snapshot.has("live"): snapshot["live"]=live_owners(c)
		return presence(c,id,party,snapshot["live"]),func(id: String) -> Dictionary:
		if not Dialogue.can_write(s,id) or _blocked(s,id) or contact_profile(c,id).is_empty() or bool(Accounts.owner(c,id).get("faceit_no_account",false)): return {}
		return inbox_context(c,s,id))

static func send_message(c: Dictionary,id: String,value: String,party: Array = [],npc_led: bool=false) -> bool:
	# The action recognizer and stored message must inspect the same text.
	value=value.strip_edges().left(300)
	if value.is_empty() or not can_message(c,id):
		return false
	var status := presence(c,id,party)
	var s := social(c)
	var was_friend: bool = id in s["friends"]
	var context := inbox_context(c,s,id)
	var action := {}
	if not load("res://scripts/link_faceit_connections.gd").is_faceit_request(value) and Dialogue.can_chat_action(c,s,id,status,context) and Dialogue.Chat.topic(value) not in ["INSULT","APOLOGY"]:
		if Dialogue.Chat.Situations.party_intent(value):
			action = {"type":"PARTY","result":"Ты не капитан этой пати." if npc_led else chat_party(c,id,party)}
		elif Dialogue.Chat.Situations.friend_intent(value):
			action = {"type":"FRIEND","result":request_friend(c,id)}
	var sent := Dialogue.send_text(c,s,id,value,status,presence_detail(c,id,status),float(context["authority"]),action,context)
	if was_friend and not id in s["friends"]:
		party.erase(id)
	return sent

static func party_accept_reason(c: Dictionary, id: String) -> String:
	if SharedQueue.LFG.locked(c).has(Accounts.owner_id(id)): return "Игрок уже договорился играть в другой пати."
	if Dialogue.minute(c)<int(npc_party_review(c,id).get("until",0)): return "Этот игрок пока не хочет снова играть с тобой."
	var reason := party_reason(c,id,true)
	return availability_reason(c,id) if reason.is_empty() else reason

# A synchronous UI pass may supply its freshly normalized social state and
# owner set. No cache survives a frame. Actual invitations use fresh reads.
static func party_invite_reason(c: Dictionary, id: String,allow_group_join: bool=false,social_view: Dictionary={},live: Variant=null) -> String:
	if not allow_group_join and SharedQueue.LFG.locked(c).has(Accounts.owner_id(id)): return "Игрок уже договорился играть в другой пати."
	if Dialogue.minute(c)<int(npc_party_review(c,id,social_view).get("until",0)): return "Этот игрок пока не хочет снова играть с тобой."
	var reason := party_reason(c,id,false,social_view)
	if not reason.is_empty():
		return reason
	var status := availability_reason(c,id,live)
	if not status.is_empty():
		return status
	var view := social(c) if social_view.is_empty() else social_view
	if Dialogue.minute(c) < int(view["party_cooldown"].get(id,0)):
		return "PARTY INVITE COOLDOWN"
	return ""

static func _party_vouch_bonus(c: Dictionary,s: Dictionary,id: String,party_members: Array) -> float:
	if party_members.is_empty(): return 0.0
	var target := contact_profile(c,id)
	if target.is_empty(): return 0.0
	var seen := {}
	var bonus := 0.0
	for raw in party_members:
		var friend_id := str(raw)
		if friend_id==id or seen.has(friend_id): continue
		seen[friend_id]=true
		if not friend_id in s["friends"] or _blocked(s,friend_id) or friend_id in s["muted"]: continue
		var link := Dialogue.friendship(c,s,friend_id)
		if not bool(link.get("active",false)): continue
		var friend_profile := contact_profile(c,friend_id)
		if friend_profile.is_empty(): continue
		var relation := RankedContacts.row(c,target,friend_profile,int(c.get("day",1)))
		if str(relation.get("status","CONTACT"))!="FRIEND" or int(relation.get("tension",0))>=55: continue
		var player_bond := Dialogue.bond(s,friend_id)
		var personal := clampf((float(player_bond.get("trust",40))-40.0)/60.0,0.0,1.0)
		var shared := clampf((float(relation.get("trust",40))-45.0)/55.0,0.0,1.0)
		var maturity := 0.55 + clampf((float(link.get("level",1))-1.0)/3.0,0.0,1.0)*0.45
		bonus += 0.035*personal*shared*maturity
	return minf(0.07,bonus)

# One shared calculation feeds both the preview and the actual, non-rerollable decision.
# The returned context is also used by the UI so the player can see why each NPC
# is likely (or unlikely) to accept the request.
static func _party_acceptance_factors(c: Dictionary,id: String,cold: bool,public_lfg: bool,party_members: Array = [],social_view: Dictionary={}) -> Dictionary:
	var p := contact_profile(c,id)
	if p.is_empty(): return {"chance":0.0,"vouch":0.0}
	var s := social(c) if social_view.is_empty() else social_view
	var bond := Dialogue.bond(s,id)
	var friendship := Dialogue.friendship(c,s,id)
	var traits := Dialogue.traits(id)
	var shared_record: Dictionary = s["shared_matches"].get(id,{})
	var rival_record: Dictionary = s["rivals"].get(id,{})
	var dm_all: Variant = s.get("dm_encounters",{})
	var dm_record: Dictionary = dm_all.get(id,{}) if dm_all is Dictionary and dm_all.get(id,{}) is Dictionary else {}
	var shared_games := maxi(0,int(shared_record.get("played",0)))
	var rival_games := maxi(0,int(rival_record.get("played",0)))
	var contact_days := maxi(maxi(0,int(dm_record.get("days",0))),maxi(0,int(friendship.get("contact_days",0))))
	var impression: Dictionary = s["impressions"].get(id,{})
	var memory := _party_memory(c,s,id)
	var memory_day := int(impression.get("party_day",impression.get("day",-1))) if not impression.is_empty() else -1
	var memory_age := maxi(0,int(c.get("day",1))-memory_day) if memory_day>=1 else -1
	var authority := Respect.score(c,{},-1,true)
	var context := {
		"trust":int(bond.get("trust",40)),
		"chemistry":int(bond.get("chemistry",0)),
		"tension":int(bond.get("tension",0)),
		"friendship_level":int(friendship.get("level",0)),
		"friendship_active":bool(friendship.get("active",false)),
		"friendship_days":int(friendship.get("days",0)),
		"friendship_matches":int(friendship.get("matches",0)),
		"friendship_contact_days":int(friendship.get("contact_days",0)),
		"shared_games":shared_games,
		"rival_games":rival_games,
		"contact_days":contact_days,
		"memory":memory,
		"memory_age":memory_age,
		"memory_reason":str(impression.get("party_reason",impression.get("reason",""))),
		"personality":personality(id),
		"sociability":int(traits.get("sociability",50)),
		"ambition":int(traits.get("ambition",50)),
		"respect":roundi(authority),
		"elo":int(p.get("elo",650)),
		"elo_gap":_gap(c,p),
		"friendship_bonus":0.0,
		"current_teammate":_current_team_mate(c,id),
		"team_bonus":0.0,
		"history_bonus":0.0,
		"personality_bonus":0.0,
		"sociability_bonus":0.0,
		"memory_bonus":0.0,
		"vouch":0.0
	}
	if id in STARTER_FRIENDS and Accounts.active_id(c)=="main" and RankedContacts.original(p) and id in s["friends"] and not _blocked(s,id) and not public_lfg:
		context["chance"] = 1.0
		return context
	var fatigue := float(Accounts.owner(c,id).get("condition",{}).get("fatigue",0.0))
	# Willingness is not a hard eligibility limit. Keep the existing social
	# distance penalty bounded even for unrestricted high-Elo parties.
	var own_elo := int(c.get("elo",650))
	var willingness_cap := 400 if own_elo<1000 else (500 if own_elo<2000 else 700)
	var chance := clampf(0.48 + float(bond["trust"])*0.004 + float(bond["chemistry"])*0.002 - float(bond["tension"])*0.005 - float(mini(_gap(c,p),willingness_cap))*0.00045 - maxf(0.0,fatigue-45.0)*0.004 + Respect.party_bonus(authority),0.08,0.96)
	if bool(context["current_teammate"]) and not cold:
		context["team_bonus"] = 0.04
		chance = minf(0.96,chance+0.04)
	if friendship["active"] and not cold:
		var friendship_bonus := float([0.0,0.0,0.03,0.08,0.13][clampi(int(friendship["level"]),0,4)])
		context["friendship_bonus"] = friendship_bonus
		chance = minf(0.96,chance+friendship_bonus)
	if Special.is_identity(Accounts.owner_id(id)):
		chance *= Special.party_factor(float(bond["trust"]),float(bond["tension"]))
	var vouch := _party_vouch_bonus(c,s,id,party_members)
	context["vouch"] = vouch
	if cold:
		# A stranger's history matters, but it never outweighs current Elo or reputation.
		var interest := _interest(c,s,id,0.05,0.06,0.55,true)
		if public_lfg: interest=maxf(interest,clampf(0.30-float(_gap(c,p))*0.0004,0.10,0.30))
		chance = minf(chance,clampf(interest+vouch,0.0,0.94))
	else:
		# Long-term teammates gradually become more willing to queue together.
		# These bonuses are deliberately small and capped; friendship is not a guarantee.
		var history_bonus := minf(0.025,log(1.0+float(shared_games))*0.008)
		history_bonus += minf(0.015,log(1.0+float(contact_days))*0.005)
		var personality_bonus := 0.025 if str(context["personality"])=="FRIENDLY" else (-0.025 if str(context["personality"])=="TOXIC" else 0.0)
		var sociability_bonus := clampf((float(context["sociability"])-50.0)*0.00035,-0.0175,0.0175)
		var memory_bonus := clampf(memory*0.05,-0.05,0.06)
		context["history_bonus"] = history_bonus
		context["personality_bonus"] = personality_bonus
		context["sociability_bonus"] = sociability_bonus
		context["memory_bonus"] = memory_bonus
		chance += history_bonus+personality_bonus+sociability_bonus+memory_bonus+vouch
	context["chance"] = clampf(chance,0.0,0.96)
	return context

static func _party_acceptance_chance(c: Dictionary,id: String,cold: bool,public_lfg: bool,party_members: Array = []) -> float:
	return float(_party_acceptance_factors(c,id,cold,public_lfg,party_members).get("chance",0.0))

# A posted vacancy is a request for applicants, not a cold invitation.
# The captain assesses the application once. The existing teammate still
# consents independently, without a second copy of the captain's selection.
static func _lfg_factors(c: Dictionary,s: Dictionary,id: String,members: Array) -> Dictionary:
	var captain:=id==str(members[0])
	var traits:=Dialogue.traits(id)
	var bond:=Dialogue.bond(s,id)
	var friendship:=Dialogue.friendship(c,s,id)
	var trust:=float(bond.get("trust",40))
	var tension:=float(bond.get("tension",0))
	var chemistry:=float(bond.get("chemistry",0))
	var played:=maxi(0,int(s["shared_matches"].get(id,{}).get("played",0)))
	var memory:=_party_memory(c,s,id)
	var affinity:=(trust-40.0)*0.003+chemistry*0.0015-tension*0.004
	affinity+=clampf(memory*0.06,-0.06,0.07)+minf(0.035,log(1.0+float(played))*0.012)
	if bool(friendship.get("active",false)):
		affinity+=0.025*clampi(int(friendship.get("level",1)),1,4)
	affinity+=_party_vouch_bonus(c,s,id,members)
	var fatigue:=float(Accounts.owner(c,id).get("condition",{}).get("fatigue",0.0))
	var chance:=0.54 if captain else 0.90
	chance+=clampf(affinity,-0.32,0.20)-maxf(0.0,fatigue-45.0)*0.003
	chance+=(float(traits.get("sociability",50))-50.0)*(0.0015 if captain else 0.0007)
	var factors: Dictionary={}
	if captain:
		var advert:=SharedQueue.LFG.advert(c,id)
		if advert.get("members",[])!=members: return {"chance":0.0}
		var roster: Array=[]
		for member in members: roster.append(contact_profile(c,str(member)))
		var wanted:=str(advert.get("role",""))
		var slots:=SharedQueue.LFG.target_size(advert)-members.size()
		factors=LfgReview.assess(c,roster,wanted if wanted in SharedQueue.LFG.ROLES else "",slots,float(traits.get("ambition",50)))
		# Keep public recognition without ranking the whole world on a click.
		var authority:=Respect.score(c,{},0,true)
		chance+=float(factors["fit"])+minf(0.08,Respect.party_bonus(authority)*0.5)
		factors["respect"]=roundi(authority)
		factors["strained"]=tension>=30.0 and affinity<0.0
		factors["poor_together"]=played>0 and (memory< -0.1 or chemistry<0.0)
	chance=clampf(chance,0.04,0.96)
	if Special.is_identity(Accounts.owner_id(id)): chance*=Special.party_factor(trust,tension)
	factors["chance"]=chance
	return factors

# An optional reply in the existing LFG notice, never a new message or consent
# roll. Only the captain speaks; a teammate's private reason stays private.
static func _lfg_decline_reply(c: Dictionary,s: Dictionary,members: Array,id: String,now: int,cold: bool,factors: Dictionary) -> String:
	if members.is_empty(): return ""
	var captain := str(members[0])
	if _blocked(s,captain) or not Dialogue.can_write(s,captain): return ""
	var profile := Accounts.primary_profile(contact_profile(c,captain))
	var nick := str(profile.get("name","")).strip_edges()
	if nick.is_empty() or bool(profile.get("faceit_no_account",false)): return ""
	var sociability := int(Dialogue.traits(captain).get("sociability",50))
	var answer := posmod(("%s/%s/%d/lfg-reply"%[Accounts.active_id(c),captain,now]).hash(),10000)
	if answer%100>=clampi(20+roundi(0.7*sociability),20,90): return ""
	var brief := answer>=5000
	var line := ""
	if id!=captain:
		line="Не все в пати согласны, сорри." if brief else "Я за, но мы не договорились по составу."
	elif bool(factors.get("strained",false)):
		line="Давай пока отдельно, надо остыть." if brief else "Между нами сейчас напряжённо. Давай в другой раз."
	elif bool(factors.get("poor_together",false)):
		line="Пока не сыгрались, сорри." if brief else "Вместе у нас не очень пошло. Сегодня поищу другого."
	elif factors.get("issue")=="ROLE":
		line="Пока ищу %s."%factors["wanted"] if brief else "Спасибо за отклик. Сейчас в приоритете %s, у тебя %s."%[factors["wanted"],factors["role"]]
	elif factors.get("issue")=="FORM":
		line="По последним играм пока пас." if brief else "Глянул последние матчи. Сейчас хочу взять кого-то в форме получше."
	elif factors.get("issue")=="ELO":
		line="Ищу ELO повыше." if brief else "В этот раз хочу взять игрока с рейтингом повыше."
	elif int(factors.get("delta",0))>0:
		line="ELO хороший, но пока пас." if brief else "ELO у тебя выше среднего по пати. Пока посмотрю другие заявки."
	else:
		line="Спасибо за отклик, пока поищу ещё." if cold else "Давай в другой раз, пока продолжу набор."
	return "%s: «%s»"%[nick,line] if not line.is_empty() else ""

# NPC consent is independent of chat cooldown and cannot be rerolled by reopening the UI.
static func request_party(c: Dictionary, id: String, online: bool, busy: bool, emit_message: bool = true, cold: bool = false, record_initiative: bool = true, public_lfg: bool = false, party_members: Array = [], lfg_feedback: Dictionary = {}) -> String:
	var group_join: bool=public_lfg and id in party_members
	if group_join:
		var vacancy := SharedQueue.LFG.join_target_reason(c,party_members)
		if not vacancy.is_empty(): return vacancy
	var reason := party_invite_reason(c,id,group_join)
	if not reason.is_empty():
		return reason
	if group_join and (not online or busy): return "PLAYER UNAVAILABLE"
	var s := social(c)
	var now := Dialogue.minute(c)
	s["party_cooldown"][id] = now + PARTY_COOLDOWN_MINUTES
	var factors := _lfg_factors(c,s,id,party_members) if group_join else _party_acceptance_factors(c,id,cold,public_lfg,party_members)
	var chance := float(factors.get("chance",0.0))
	var roll := float(posmod(("%s/%s/%d/party" % [Accounts.active_id(c),id,now]).hash(),10000))/10000.0
	var accepted: bool = online and not busy and (paid_partner(c,id) or roll < chance)
	if emit_message:
		Dialogue.emit(c,s,id,"ACCEPT" if accepted else "BUSY","PARTY")
	if not accepted:
		if group_join and online and not busy and not emit_message:
			var reply := _lfg_decline_reply(c,s,party_members,id,now,cold,factors)
			if not reply.is_empty(): lfg_feedback["notice"]=reply
			elif id!=str(party_members[0]): lfg_feedback["notice"]="Не все участники пати одобрили заявку."
			else: lfg_feedback["notice"]=LfgReview.declined(factors)
		return "PLAYER UNAVAILABLE" if not online or busy else "PARTY INVITATION DECLINED"
	# A successful invitation may be retried after leaving, but never by spam-clicking.
	s["party_cooldown"][id] = now + 15
	if record_initiative and id in s["friends"] and not id in s["muted"]:
		Reciprocity.record(s,id,"outgoing",int(c.get("day",1)))
		# An accepted outgoing invite already satisfies an outstanding incoming one.
		if id in s["invites"]:
			s["invites"].erase(id)
			s["invite_expiry"].erase(id)
			s["requeue_offers"].erase(id)
			s["reciprocal_offers"].erase(id)
	return "PARTY INVITATION ACCEPTED"

# Preview exact admission constraints without granting a temporary guest pass.
static func npc_party_review(c: Dictionary,id: String,social_view: Dictionary={}) -> Dictionary:
	var view:=social(c) if social_view.is_empty() else social_view
	var all: Variant=view.get("npc_party_reviews",{})
	if not all is Dictionary: return {}
	var record: Variant=all.get(id,{})
	if not record is Dictionary: return {}
	var p:=contact_profile(c,id)
	if p.is_empty(): return {}
	var uid:=str(p.get("account_uid",p.get("faceit_account_uid",id)))
	if record.has("uid") and record["uid"]!=uid: return {}
	return record

static func record_npc_party_review(c: Dictionary,id: String,pressure: float,action: String,until: int=0) -> void:
	var p:=contact_profile(c,id)
	if p.is_empty(): return
	var s:=social(c)
	var all: Dictionary=s.get("npc_party_reviews",{}) if s.get("npc_party_reviews",{}) is Dictionary else {}
	var now:=Dialogue.minute(c)
	var old:=npc_party_review(c,id)
	all[id]={"uid":str(p.get("account_uid",p.get("faceit_account_uid",id))),"pressure":clampf(pressure,0.0,6.0),"at":now,"action":action,"until":maxi(until,int(old.get("until",0)))}
	while all.size()>48:
		var oldest: String=str(all.keys()[0])
		for key in all:
			if int(all[key].get("at",0))<int(all[oldest].get("at",0)): oldest=str(key)
		all.erase(oldest)
	s["npc_party_reviews"]=all

# A visible advert may outlive this account's right to reply, or expire
# before that right returns. Capture the latest member cooldown, not the
# advert's lifetime. Nothing here issues an invitation or infers a past result.
static func _lfg_retry_notice(c: Dictionary,s: Dictionary,members: Array,now: int,feedback: Dictionary) -> void:
	var retry_at := now
	var nick := ""
	for raw in members:
		var id := str(raw)
		var deadline := int(s["party_cooldown"].get(id,0))
		if deadline<=retry_at: continue
		retry_at=deadline
		nick=str(Accounts.primary_profile(contact_profile(c,id)).get("name","")).strip_edges()
	if retry_at<=now: return
	var at := posmod(retry_at,1440)
	var days := floori(float(retry_at)/1440.0)-floori(float(now)/1440.0)
	var day := "" if days==0 else ("завтра " if days==1 else "через %d дн. "%days)
	feedback["retry_at"]=retry_at
	feedback["notice"]=("%s: "%nick if not nick.is_empty() else "")+"повторный запрос не раньше %s%02d:%02d."%[day,floori(float(at)/60.0),at%60]

static func join_party_reason(c: Dictionary, members: Array,_public_lfg: bool = true,feedback: Dictionary = {}) -> String:
	feedback.clear()
	# All entry points share the persisted captain's advertised intention.
	# A computed friend group is not an invitation and a full duo cannot
	# be converted to a trio by a third person's request.
	if members.is_empty(): return "NO AVAILABLE NPC PARTY"
	var target_reason := SharedQueue.LFG.join_target_reason(c,members)
	if not target_reason.is_empty(): return target_reason
	if members.size() not in [1,2]: return "PARTY FULL"
	var low:=int(c.get("elo",650))
	var high:=low
	for raw in members:
		var id := str(raw)
		if Dialogue.minute(c)<int(npc_party_review(c,id).get("until",0)): return "Этот игрок пока не хочет снова играть с тобой."
		var p:=contact_profile(c,id)
		if p.is_empty(): return "NO AVAILABLE NPC PARTY"
		low=mini(low,int(p["elo"]))
		high=maxi(high,int(p["elo"]))
	if not SharedQueue.LFG.compatible_elo(low,high):
		feedback["notice"]="Разница в пати: %d ELO. Допустимо до %d."%[high-low,SharedQueue.LFG.gap(low)]
		return "PARTY ELO GAP TOO LARGE"
	# Reject an advertisement whose existing members no longer fit one another.
	var people: Array=[]
	for raw in members: people.append(Accounts.owner(c,str(raw)))
	if not SharedQueue.LFG._valid_group(people): return "NO AVAILABLE NPC PARTY"
	var s := social(c)
	var original: Dictionary = s["requeue_until"]
	var temporary := original.duplicate()
	var now := Dialogue.minute(c)
	for raw in members:
		var id := str(raw)
		if not id in s["friends"]: temporary[id]=now+120
	s["requeue_until"]=temporary
	var reason := validate_party(c,members)
	if reason.is_empty():
		for raw in members:
			var id := str(raw)
			reason=party_invite_reason(c,id,true,s)
			# Public presence already checked the current routine and DM. A
			# future AIM reservation can still prevent the actual ranked invite.
			if reason.is_empty() and Activity.cup_overlaps(Accounts.owner(c,id),int(c.get("day",1)),int(c.get("calendar",{}).get("minute",queue_hour(c)*60)),Activity.CUP_FACEIT_RESERVE):
				reason="PLAYER UNAVAILABLE"
				feedback["notice"]="Участник уже занят на время матча."
			if not reason.is_empty(): break
	s["requeue_until"]=original
	if reason=="PARTY INVITE COOLDOWN": _lfg_retry_notice(c,s,members,now,feedback)
	return reason

static func join_party_preview(c: Dictionary,members: Array,public_lfg: bool = true) -> Dictionary:
	var reason := join_party_reason(c,members,public_lfg)
	if not reason.is_empty(): return {"reason":reason,"chance":0.0,"members":[]}
	var s := social(c)
	var overall := 1.0
	var respect := 0
	var rows: Array=[]
	for raw in members:
		var id := str(raw)
		var p := Accounts.primary_profile(contact_profile(c,id))
		if p.is_empty(): return {"reason":"NO AVAILABLE NPC PARTY","chance":0.0,"members":[]}
		var factors:=_lfg_factors(c,s,id,members)
		var chance:=1.0 if paid_partner(c,id) else float(factors.get("chance",0.0))
		overall*=chance
		if id==str(members[0]): respect=int(factors.get("respect",0))
		# Expose the published FACEIT profile, not private reasons or the owner.
		var encounters:=int(s["shared_matches"].get(id,{}).get("played",0))+int(s["rivals"].get(id,{}).get("played",0))
		rows.append({"id":id,"name":str(p.get("name","")),"friend":id in s["friends"],"encounters":encounters,
			"elo":int(p["elo"]),"elo_gap":_gap(c,p),"chance":chance})
	return {"reason":"","chance":clampf(overall,0.0,1.0),"members":rows,"respect":respect}

static func request_join_party(c: Dictionary, members: Array,public_lfg: bool = true,feedback: Dictionary = {}) -> String:
	var preview := join_party_reason(c,members,public_lfg,feedback)
	if not preview.is_empty():
		return preview
	# Check everyone before recording any vote/cooldown. This transaction
	# is synchronous and guards the same routine as the old per-member call.
	var day:=int(c.get("day",1))
	var minute:=int(c.get("calendar",{}).get("minute",queue_hour(c)*60))
	for raw in members:
		if not available(c,str(raw),day,minute):
			feedback["notice"]="Участник пати сейчас недоступен."
			return "PLAYER UNAVAILABLE"
	var s := social(c)
	var old_guests: Dictionary = s["requeue_until"].duplicate(true)
	var now := Dialogue.minute(c)
	for raw in members:
		var id := str(raw)
		if not id in s["friends"]:
			s["requeue_until"][id] = now+120
	var reason := validate_party(c,members)
	if reason.is_empty():
		for raw in members:
			var id := str(raw)
			var accepted := request_party(c,id,true,false,false,not id in s["friends"],false,true,members,feedback)
			if accepted != "PARTY INVITATION ACCEPTED":
				reason = accepted
				break
	if not reason.is_empty():
		s["requeue_until"] = old_guests
		return reason
	return "JOINED NPC PARTY"

# Candidate consent remains identical to ordinary party admission. No
# outgoing initiative is credited to the player for a captain's invite.
static func request_npc_led_recruit(c: Dictionary,id: String,members: Array) -> String:
	if members.size()!=1 or id in members: return "PARTY FULL"
	if not SharedQueue.LFG.can_recruit(c,id,members): return "PLAYER UNAVAILABLE"
	var now:=Dialogue.minute(c)
	if now<int(npc_party_review(c,id).get("until",0)): return "PARTY INVITATION DECLINED"
	var s:=social(c)
	var old_guests: Dictionary=s["requeue_until"].duplicate()
	var cold: bool=not (id in s["friends"])
	if cold: s["requeue_until"][id]=now+180
	var proposed:=members.duplicate()
	proposed.append(id)
	var reason:=validate_party(c,proposed)
	if reason.is_empty():
		reason=request_party(c,id,available(c,id,int(c.get("day",1)),int(c.get("calendar",{}).get("minute",0))),false,false,cold,false,true,members)
	if reason!="PARTY INVITATION ACCEPTED": s["requeue_until"]=old_guests
	return reason

static func queue_party_reason(c: Dictionary, party: Array) -> String:
	if party.size()>PARTY_LIMIT: return "PARTY TOO LARGE"
	var contract: Dictionary=c.get("darknet_service",{}).get("active",{})
	var helper:=str(contract.get("helper_account",""))
	if not helper.is_empty() and Accounts.active_id(c)==str(contract.get("slot","")) and not helper in party:
		return "Для совместного буста нужен согласованный напарник в пати."
	return validate_party(c,party)

static func validate_party(c: Dictionary, party: Array, incoming_id: String = "") -> String:
	if party.size() > PARTY_LIMIT:
		return "PARTY FULL"
	var owners := {}
	var low := int(c.get("elo",650))
	var high := low
	for raw in party:
		var id := str(raw)
		var reason := party_reason(c,id,id == incoming_id)
		if not reason.is_empty():
			return reason
		var owner := Accounts.owner_id(id)
		if owners.has(owner):
			return "DUPLICATE PLAYER"
		owners[owner] = true
		var elo := int(contact_profile(c,id)["elo"])
		low = mini(low,elo)
		high = maxi(high,elo)
	if not NPCParties.rating_compatible(low,high):
		# A current professional teammate is a roster-approved exception;
		# unrelated mixed-rank stacks still need earned friendship and consent.
		var s := social(c)
		var allowed := true
		for raw in party:
			var member_id := str(raw)
			if not _current_team_mate(c,member_id) and not mixed_friend_day(c,s,member_id):
				allowed = false
				break
		if not allowed:
			return "PARTY ELO GAP TOO LARGE"
	return ""

static func _review_friendships(c: Dictionary,s: Dictionary,day: int) -> void:
	if day <= int(s["friend_review_day"]):
		return
	s["friend_review_day"] = day
	for raw in s["friends"].duplicate():
		var id := str(raw)
		# Current professional teammates remain FACEIT friends while the
		# roster contract is active; a bad social roll cannot silently remove them.
		Dialogue.remember_friendship(c,s,id)
		if _current_team_mate(c,id):
			continue
		var bond := Dialogue.bond(s,id)
		if int(bond["trust"]) > 10 or int(bond["tension"]) < 80:
			continue
		# A serious falling out can end a friendship, but never merely an Elo change.
		var since := int(s["friend_links"].get(id,{}).get("day",day))
		if day-since < 7:
			continue
		s["friends"].erase(id)
		if s["team_friends"].has(id):
			s["team_friends"].erase(id)
			_remove_reciprocal_team_friend(c,id)
		s["friend_links"].erase(id)
		s["party_reciprocity"].erase(id)
		s["reciprocal_offers"].erase(id)
		s["invites"].erase(id)
		s["invite_expiry"].erase(id)
		s["friend_requests"][id] = {"status":"FRIENDSHIP ENDED","resolved":day,"due":day}
		s["friend_cooldown"][id] = day+REQUEST_COOLDOWN

static func social(career: Dictionary) -> Dictionary:
	var has_account := Accounts.has_account(career)
	var s: Dictionary = career.get("faceit_social", {}) if has_account and career.get("faceit_social", {}) is Dictionary else {}
	var defaults := {"friends": STARTER_FRIENDS.duplicate() if Accounts.active_id(career) == "main" else [], "team_friends": [], "invites": [], "relationships": {}, "country": "EU", "last_invite_day": 0, "muted": [], "blocked": [], "shared_matches": {}, "queue_hour": 19, "community": "", "qualification": {}, "qualification_titles": 0, "invite_expiry": {}, "invite_cooldown": {}, "community_stats": {}, "commendations": {}, "season_titles": {}, "rivals": {}, "bonds": {}, "dialogue_feed": [], "dm_threads": {}, "dialogue_serial": 0, "last_social_tick": -10000, "last_unsolicited": -10000, "friend_requests": {}, "friend_cooldown": {}, "request_day": -1, "request_count": 0, "legacy_contacts": [], "friend_links": {}, "party_cooldown": {}, "friend_review_day": -1, "impressions": {}, "requeue_offers": {}, "requeue_until": {}, "social_offer_count": 0, "social_offer_day": -1, "dm_encounters": {}, "dm_offer_day": -10000, "dm_pending_offer": {}, "party_reciprocity": {}, "reciprocal_offers": {}, "reciprocal_tick": -10000, "reciprocal_day": -1, "reciprocal_prune_day": -1, "opponent_contact_until": {}, "opponent_party_offers": {}, "duel_offers": {}}
	for key in defaults:
		var fallback = defaults[key]
		var value = s.get(key)
		if not s.has(key) or (not (value is int or value is float) if fallback is int or fallback is float else typeof(value) != typeof(fallback)):
			s[key] = fallback
	s["country"] = "EU"
	# No active account: callers can read a neutral schema, not restore roster
	# friendships or resolve old requests into a nonexistent FACEIT account.
	if not has_account:
		s["friendship_v2"]=true
		return s
	var day := int(career.get("day", 1))
	if int(s["reciprocal_prune_day"])!=day:
		Reciprocity.prune(s,day)
		s["reciprocal_prune_day"]=day
	for id in s["invites"].duplicate():
		if career.get("npc_generations", {}).get("retired", {}).has(Accounts.owner_id(str(id))):
			s["invites"].erase(id)
			s["invite_expiry"].erase(id)
			s["requeue_offers"].erase(id)
			continue
		if not s["invite_expiry"].has(id):
			s["invite_expiry"][id] = day + 3
		if day >= int(s["invite_expiry"][id]) or _blocked(s,str(id)) or id in s["muted"]:
			s["invites"].erase(id)
			s["invite_expiry"].erase(id)
			s["requeue_offers"].erase(id)
	for id in s["opponent_party_offers"].keys():
		if not id in s["invites"]: s["opponent_party_offers"].erase(id)
	for id in s["duel_offers"].keys():
		var offer: Variant = s["duel_offers"][id]
		var outcome := ""
		if not _valid_duel_offer(offer):
			outcome="UNAVAILABLE"
		elif day>=int(offer["expires"]):
			outcome="EXPIRED"
		elif _blocked(s,str(id)) or id in s["muted"] or career.get("npc_generations",{}).get("retired",{}).has(Accounts.owner_id(str(id))):
			outcome="UNAVAILABLE"
		if not outcome.is_empty():
			s["duel_offers"].erase(id)
			_mark_duel_outcome(career,str(id),outcome)
	for id in s["opponent_contact_until"].keys():
		if day>=int(s["opponent_contact_until"][id]): s["opponent_contact_until"].erase(id)
	for id in s["reciprocal_offers"].keys():
		if not id in s["invites"]:
			s["reciprocal_offers"].erase(id)
	for id in s["requeue_until"].keys():
		if Dialogue.minute(career) >= int(s["requeue_until"][id]):
			s["requeue_until"].erase(id)
	career["faceit_social"] = s
	_migrate_friends(career,s)
	# Promote current roster members into the real account friend list so every
	# FACEIT system (party, messages, requeue, matchmaking and profile UI) sees
	# the same relationship. The snapshot remains after later transfers.
	var current_team_ids: Array = current_team_friend_ids(career,"you")
	var current_team_tag := str(career.get("pro_career",{}).get("contract",{}).get("tag",""))
	for id in current_team_ids:
		if _blocked(s,id):
			continue
		Dialogue.sync_team_status(career,s,id,true,current_team_tag)
		if not s["team_friends"].has(id):
			s["team_friends"].append(id)
		if not s["friends"].has(id):
			s["friends"].append(id)
		# A pending friend request becomes redundant when the roster itself creates
		# the friendship. Resolve it once so it cannot later append a duplicate link.
		var team_request: Variant = s["friend_requests"].get(id,{})
		if team_request is Dictionary and str(team_request.get("status","")) in ["PENDING","INCOMING"]:
			team_request["status"] = "ACCEPTED"
			team_request["resolved"] = day
			team_request["reason"] = "TEAMMATE"
			s["friend_requests"][id] = team_request
	# A transfer ends the shared roster spell, not the friendship itself.
	# Record the departure once; old team snapshots remain in the friends list.
	for raw_former in s["team_friends"].duplicate():
		var former_id := str(raw_former)
		if former_id.is_empty() or former_id == "you" or current_team_ids.has(former_id) or not s["friends"].has(former_id) or _blocked(s,former_id):
			continue
		Dialogue.sync_team_status(career,s,former_id,false)
	# Older saved snapshots are also restored after transfer.
	for raw in s["team_friends"].duplicate():
		var id := str(raw)
		if id.is_empty() or id == "you" or _blocked(s,id):
			continue
		if not s["friends"].has(id):
			s["friends"].append(id)
		# The roster link is immediate; it does not wait for an NPC request roll.
		if not s["friend_links"].get(id,{}) is Dictionary or s["friend_links"].get(id,{}).is_empty():
			s["friend_links"][id] = Dialogue.new_friend_link(career,s,id,"LEGACY_TEAMMATE")
		if not current_team_ids.has(id):
			Dialogue.sync_team_status(career,s,id,false)
		var saved_request: Variant = s["friend_requests"].get(id,{})
		if saved_request is Dictionary and str(saved_request.get("status","")) in ["PENDING","INCOMING"]:
			saved_request["status"] = "ACCEPTED"
			saved_request["resolved"] = day
			saved_request["reason"] = "TEAMMATE"
			s["friend_requests"][id] = saved_request
	# Repair missing legacy links once, without restarting existing friendship dates.
	for raw in s["friends"]:
		var id := str(raw)
		if not s["friend_links"].get(id,{}) is Dictionary or s["friend_links"].get(id,{}).is_empty():
			s["friend_links"][id] = Dialogue.new_friend_link(career,s,id,"STARTER" if id in STARTER_FRIENDS else "ESTABLISHED")
		var link: Dictionary = s["friend_links"][id]
		if not link.has("matches_at_start"):
			link["matches_at_start"] = 0
		if not link.has("day"):
			link["day"] = day
	if int(s["request_day"]) != day:
		s["request_day"] = day
		s["request_count"] = 0
	if int(s["social_offer_day"]) != day:
		s["social_offer_day"] = day
		s["social_offer_count"] = 0
	_resolve_requests(career,s,day)
	# Old saves can contain duplicate friend IDs from overlapping requests and
	# roster migration. Normalize once here so every UI/count uses one entry.
	var unique_friends: Dictionary = {}
	var clean_friends: Array = []
	for raw_friend in s["friends"]:
		var friend_id := str(raw_friend)
		if friend_id.is_empty() or friend_id == "you" or unique_friends.has(friend_id):
			continue
		unique_friends[friend_id] = true
		clean_friends.append(friend_id)
	clean_friends.sort()
	s["friends"] = clean_friends
	var unique_team: Dictionary = {}
	var clean_team: Array = []
	for raw_team in s["team_friends"]:
		var team_id := str(raw_team)
		if team_id.is_empty() or team_id == "you" or unique_team.has(team_id):
			continue
		unique_team[team_id] = true
		clean_team.append(team_id)
	clean_team.sort()
	s["team_friends"] = clean_team
	_review_friendships(career,s,day)
	return s

# UI reads one normalized state for the whole list instead of running
# migration/request resolution once per contact.
static func is_friend_in(career: Dictionary,s: Dictionary,id: String) -> bool:
	return (id in s["friends"] or _current_team_mate(career,id)) and not _blocked(s,id)

static func is_friend(career: Dictionary, id: String) -> bool:
	return is_friend_in(career,social(career),id)

static func set_friend(career: Dictionary, id: String, enabled: bool) -> void:
	if enabled:
		request_friend(career,id)
		return
	var s := social(career)
	if _current_team_mate(career,id) and not _blocked(s,id):
		return
	if id in s["team_friends"]:
		s["team_friends"].erase(id)
		_remove_reciprocal_team_friend(career,id)
	if id in s["friends"]:
		s["friends"].erase(id)
		s["friend_links"].erase(id)
		s["party_reciprocity"].erase(id)
		s["reciprocal_offers"].erase(id)
		s["invites"].erase(id)
		s["invite_expiry"].erase(id)
		s["friend_requests"].erase(id)
		s["friend_cooldown"][id] = int(career.get("day",1))+7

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

static func vote(lobby: Dictionary, map_vote: String, server_vote: String, rng: RandomNumberGenerator) -> void:
	var maps := {}
	var servers := {}
	for m in MAPS:
		maps[m] = 0
	for s in SERVERS:
		servers[s] = 0
	var preferred_map: String = map_vote if map_vote in MAPS else MAPS[0]
	var preferred_server: String = server_vote if server_vote in SERVERS else SERVERS[0]
	maps[preferred_map] += 1
	servers[preferred_server] += 1
	for p in lobby["ours"] + lobby["theirs"]:
		if p["id"] == "you":
			continue
		var m: String = MAPS[absi(str(p["id"]).hash()) % MAPS.size()] if rng.randf() < 0.65 else MAPS[rng.randi_range(0, MAPS.size()-1)]
		var server: String = SERVERS[0]
		if rng.randf() < 0.25:
			server = SERVERS[rng.randi_range(0, SERVERS.size()-1)]
		maps[m] += 1
		servers[server] += 1
	lobby["map"] = _winner(maps, preferred_map)
	lobby["server"] = _winner(servers, preferred_server)
	lobby["map_votes"] = maps
	lobby["server_votes"] = servers

static func _winner(votes: Dictionary, preferred: String) -> String:
	var winner := preferred
	for option in votes:
		if int(votes[option]) > int(votes[winner]):
			winner = str(option)
	return winner

# Match-based scouting is private to the human career. Progress is stored
# separately from social counters so old match totals cannot reveal hidden stats.
const SCOUTING_FIELD := "faceit_scouting_v1"
const SCOUTING_DAILY_RETENTION := 0.9995
const SCOUTING_BASE_GAIN := 12.5 # 2.5x the former 5% per encounter.

static func _legacy_scouting_progress(career: Dictionary, id: String) -> float:
	var social_state: Variant = career.get("faceit_social", {})
	if not social_state is Dictionary: return 0.0
	var together := int(social_state.get("shared_matches", {}).get(id, {}).get("played", 0))
	var against := int(social_state.get("rivals", {}).get(id, {}).get("played", 0))
	return minf(100.0, SCOUTING_BASE_GAIN * (float(together) * 2.0 + float(against) * 1.5))

static func scouting_progress(career: Dictionary, id: String) -> float:
	if id.is_empty() or id == "you": return 0.0
	var root: Variant = career.get(SCOUTING_FIELD, {})
	if not root is Dictionary: return _legacy_scouting_progress(career, id)
	var row: Variant = root.get(id, {})
	if not row is Dictionary: return _legacy_scouting_progress(career, id)
	var stored := clampf(float(row.get("progress", 0.0)), 0.0, 100.0)
	var age := maxi(0, int(career.get("day", 1)) - int(row.get("last_day", career.get("day", 1))))
	return clampf(stored * pow(SCOUTING_DAILY_RETENTION, float(age)), 0.0, 100.0)

static func _record_scouting_match(career: Dictionary, lobby: Dictionary) -> void:
	var root: Variant = career.get(SCOUTING_FIELD, {})
	if not root is Dictionary or root.is_read_only(): root = {}
	var day := maxi(1, int(career.get("day", 1)))
	var party: Array = lobby.get("party_ids", []) if lobby.get("party_ids", []) is Array else []
	for side in ["ours", "theirs"]:
		var participants: Variant = lobby.get(side, [])
		if not participants is Array: continue
		for raw in participants:
			if not raw is Dictionary: continue
			var id := str(raw.get("id", "")).strip_edges()
			if id.is_empty() or id == "you": continue
			var multiplier := 1.5
			if side == "ours":
				multiplier = 3.0 if id in party else 2.0
			var previous: Variant = root.get(id, {})
			var row: Dictionary = previous.duplicate(true) if previous is Dictionary else {}
			var progress := clampf(float(row.get("progress", _legacy_scouting_progress(career, id))), 0.0, 100.0)
			var age := maxi(0, day - int(row.get("last_day", day)))
			progress *= pow(SCOUTING_DAILY_RETENTION, float(age))
			row["progress"] = minf(100.0, progress + SCOUTING_BASE_GAIN * multiplier)
			row["last_day"] = day
			row["encounters"] = maxi(0, int(row.get("encounters", 0))) + 1
			row["side"] = "ALLY" if side == "ours" else "ENEMY"
			row["party_matches"] = maxi(0, int(row.get("party_matches", 0))) + int(side == "ours" and id in party)
			root[id] = row
	career[SCOUTING_FIELD] = root

static func after_match(career: Dictionary, result: Dictionary) -> void:
	var s := social(career)
	var relations: Dictionary = s["relationships"]
	var lobby: Dictionary = result.get("lobby", {})
	if lobby.is_empty():
		return
	_record_scouting_match(career, lobby)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var chat: Array = []
	var chat_ru: Array = []
	var prior_invites: Array = s["invites"].duplicate()
	var prior_requests: Dictionary = s["friend_requests"].duplicate(true)
	var impression := match_impression(career,result)
	var opponent_offer := maybe_special_match_message(career,result,impression,rng)
	if opponent_offer.is_empty(): opponent_offer=maybe_opponent_reaction(career,result,impression,rng)
	for p in lobby["ours"]:
		var id: String = p["id"]
		if id == "you":
			continue
		var kind := personality(id)
		var records: Dictionary = s["shared_matches"]
		var record: Dictionary = records.get(id, {"played": 0, "wins": 0, "recent": []})
		record["played"] = int(record["played"]) + 1
		record["wins"] = int(record["wins"]) + int(bool(result["won"]))
		var recent: Array = record["recent"]
		var reaction: Dictionary = lobby.get("role_plan_ours", {}).get("reactions", {}).get(id, {})
		var player_stats: Dictionary = result.get("player_stats", {}).get(id, {})
		record["conflicts"] = int(record.get("conflicts", 0)) + int(bool(reaction.get("role_conflict", false)) and float(reaction.get("stress", 0.0)) > 2.0)
		record["rating_sum"] = float(record.get("rating_sum", 0.0)) + float(player_stats.get("rating", 0.0))
		record["our_rating_sum"] = float(record.get("our_rating_sum",0.0)) + float(result.get("player_rating",1.0))
		record["our_rated"] = int(record.get("our_rated",0)) + 1
		record["rated"] = int(record.get("rated", 0)) + int(player_stats.has("rating"))
		recent.append({"day": int(career["day"]), "map": str(result.get("map", "")), "won": bool(result["won"]), "score": "%d:%d" % [int(result.get("our_score", 0)), int(result.get("enemy_score", 0))], "role": str(p.get("role", p.get("preferred_role", ""))), "reaction": str(reaction.get("state", "")), "rating": float(player_stats.get("rating", -1.0))})
		if recent.size() > 20:
			recent.pop_front()
		records[id] = record
		var affinity := int(relations.get(id, 0))
		var change := 2 if kind == "FRIENDLY" else (-2 if kind == "TOXIC" else 1)
		if bool(result["won"]):
			change += 1
		change += int(reaction.get("relationship_delta", 0))
		relations[id] = clampi(affinity+change, -10, 10)
		if is_blocked(career, id):
			continue
		var msg := Dialogue.on_match(career, s, id, result, reaction, p)
		_remember(career,s,id,impression,reaction)
		if id in lobby.get("party_ids",[]):
			if id in s["friends"] and not id in s["muted"]:
				Reciprocity.record(s,id,"played",int(career["day"]))
		else:
			maybe_invite(career,id,bool(result["won"]),rng)
		if not msg.is_empty():
			chat.append("%s: %s" % [p["name"], Dialogue.message_text(msg,"en")])
			chat_ru.append("%s: %s" % [p["name"], Dialogue.message_text(msg,"ru")])
	var rival_personalities := {}
	for p in lobby.get("theirs", []):
		rival_personalities[str(p["id"])] = personality(str(p["id"]))
	Memories.rivals(s,result,int(career["day"]),rival_personalities)
	for note in result.get("rival_notes",[]):
		var kind := str(note["kind"])
		if kind == "RESPECT" or kind == "REVENGE":
			Dialogue.adjust(s,str(note["id"]),3,1,-1)
		elif kind == "TEASE":
			Dialogue.adjust(s,str(note["id"]),-1,0,2)
	for p in lobby.get("theirs", []):
		var id := str(p["id"])
		if not _blocked(s,id) and not id in s["muted"]:
			_remember(career,s,id,impression,{},true)
			if id!=str(opponent_offer.get("id","")) and float(impression["impact"]) >= 0.65 and int(impression["duel_wins"].get(id,0)) >= 2:
				maybe_invite(career,id,bool(result["won"]),rng,true)
	var club := str(s["community"])
	if not club.is_empty():
		var progress: Dictionary = s["community_stats"].get(club, {"played": 0, "wins": 0, "points": 0})
		progress["played"] = int(progress["played"]) + 1
		progress["wins"] = int(progress["wins"]) + int(bool(result["won"]))
		var allies := 0
		for p in lobby["ours"]:
			if p["id"] != "you" and community_for(str(p["id"])) == club:
				allies += 1
		progress["points"] = int(progress["points"]) + (3 if result["won"] else 1) + allies
		s["community_stats"][club] = progress
	var offers: Array = []
	if opponent_offer.get("type","") in ["DUEL","MESSAGE"]: offers.append(opponent_offer)
	for id in s["invites"]:
		if not id in prior_invites:
			offers.append({"id":str(id),"type":"PARTY","reason":"RESPECTS YOU AS AN OPPONENT" if s["opponent_party_offers"].has(id) else impression_label(career,str(id))})
	for id in s["friend_requests"]:
		var request: Dictionary = s["friend_requests"][id]
		if request.get("status","") == "INCOMING" and prior_requests.get(id,{}).get("status","") != "INCOMING":
			offers.append({"id":str(id),"type":"FRIEND","reason":request.get("reason",impression_label(career,str(id)))})
	result["new_followers"] = Followers.observe(career,result,Followers.ranks(career),int(career["day"]))
	result["social_offers"] = offers
	result["team_chat"] = chat
	result["team_chat_ru"] = chat_ru
	advance_qualification(career, bool(result["won"]),result)


static func is_blocked(career: Dictionary, id: String) -> bool:
	return _blocked(social(career),id)

static func is_muted(career: Dictionary, id: String) -> bool:
	return id in social(career)["muted"]

static func set_restriction(career: Dictionary, id: String, kind: String, enabled: bool) -> void:
	if id == "you" or not kind in ["muted", "blocked"]:
		return
	var s := social(career)
	var entries: Array = s[kind]
	if enabled and not entries.has(id):
		entries.append(id)
	elif not enabled:
		entries.erase(id)
	if kind == "blocked" and enabled:
		var affected: Array = [id]
		# Blocking a known main account also blocks its aliases internally.
		for candidate in s["friends"] + s["invites"] + s["friend_requests"].keys():
			if Accounts.owner_id(str(candidate)) == id and not affected.has(candidate):
				affected.append(candidate)
		for target in affected:
			s["friends"].erase(target)
			if s["team_friends"].has(target):
				s["team_friends"].erase(target)
				_remove_reciprocal_team_friend(career,str(target))
			s["friend_links"].erase(target)
			s["party_reciprocity"].erase(target)
			s["reciprocal_offers"].erase(target)
			s["invites"].erase(target)
			s["invite_expiry"].erase(target)
			s["friend_requests"].erase(target)
			s["requeue_offers"].erase(target)
			s["requeue_until"].erase(target)
		var threads: Dictionary = s["dm_threads"]
		for target in threads.keys():
			if str(target) in affected or Accounts.owner_id(str(target))==id:
				threads.erase(target)
		var feed: Array = s["dialogue_feed"]
		for msg in feed.duplicate():
			if str(msg.get("id","")) in affected or Accounts.owner_id(str(msg.get("id",""))) == id:
				feed.erase(msg)

static func reputation(career: Dictionary, id: String) -> int:
	var base := 38 if personality(id) == "TOXIC" else (80 if personality(id) == "FRIENDLY" else 60)
	var s := social(career)
	var votes: Dictionary = s["commendations"].get(id, {})
	var history: Dictionary = s["shared_matches"].get(id, {})
	return clampi(base + int(s["relationships"].get(id, 0))*2 + clampi(int(votes.get("positive", 0))-int(votes.get("negative", 0)), -10, 10)*2 - mini(10, int(history.get("conflicts", 0))), 0, 100)

# This is simulated queue time, not the computer's clock.
static func online_at(id: String, day: int, hour: int) -> bool:
	var bucket := absi(("%s:%d" % [id, day]).hash()) % 100
	var limit := 75 if hour>=17 and hour<=23 else (48 if hour>=10 else (40 if hour<3 else 32))
	return bucket < limit

static func night_queue(hour: int) -> bool:
	return hour >= 22 or hour < 8

# Elite queues have a smaller population, so allow broader individual Elo gaps
# from the first stage. Keep the low-rating daytime queue narrow.
static func base_search_radius(elo: float) -> int:
	return RankedPolicy.base_radius(elo)

static func search_ranges(career: Dictionary, party: Array = []) -> Array:
	var total := float(career.get("elo",650))
	var count := 1
	for id in party:
		var profile := contact_profile(career,str(id))
		if not profile.is_empty():
			total += float(profile.get("elo",650))
			count += 1
	return RankedPolicy.ranges(total/float(count),queue_hour(career))

static func queue_hour(career: Dictionary) -> int:
	if career.get("calendar", {}) is Dictionary and career.get("calendar", {}).has("minute"):
		return clampi(floori(float(career["calendar"]["minute"]) / 60.0), 0, 23)
	return clampi(int(social(career)["queue_hour"]), 0, 23)

static func available(career: Dictionary, id: String, day: int, minute: int) -> bool:
	return Activity.can_account(career,id,day,minute)

# Count actual people, never account aliases or a generated display number.
# Ready-to-play and in-session are separate, non-overlapping populations.
# Both the exact synchronous API and the budgeted presentation path use the
# same accumulator. Existing simulation callers never receive a coroutine.
static func _online_context(career: Dictionary) -> Dictionary:
	var human: Dictionary=career.get("shared_faceit_queue",{}).get("human",{})
	var phase:=str(human.get("phase",""))
	var reserved: Dictionary={}
	for raw in SharedQueue.reserved(career):
		reserved[Accounts.owner_id(str(raw))]=true
	var party: Dictionary={}
	if phase=="SEARCHING":
		for raw in human.get("party",[]):
			party[Accounts.owner_id(str(raw))]=true
	return {"day":int(career.get("day",1)),"minute":int(career.get("calendar",{}).get("minute",queue_hour(career)*60)),"live":live_owners(career),"queue":SharedQueue.entries_of(career),"phase":phase,"reserved":reserved,"party":party,"seen":{},"available":0,"in_match":0,"accepting":0,"searching":0,"queue_elo_bands":[0,0,0,0],"queue_levels":[0,0,0,0,0,0,0,0,0,0]}

static func _online_scan(career: Dictionary,players: Array,begin: int,end: int,s: Dictionary) -> void:
	var day:=int(s["day"])
	var minute:=int(s["minute"])
	var phase:=str(s["phase"])
	var live: Dictionary=s["live"]
	var reserved: Dictionary=s["reserved"]
	var queue: Dictionary=s["queue"]
	var party: Dictionary=s["party"]
	var seen: Dictionary=s["seen"]
	var track:=s.has("members")
	var members: Dictionary=s.get("members",{})
	var retired: Dictionary=career.get("npc_generations",{}).get("retired",{})
	var available:=int(s["available"])
	var in_match:=int(s["in_match"])
	var accepting:=int(s["accepting"])
	var searching:=int(s["searching"])
	var elo_bands: Array=s["queue_elo_bands"]
	var queue_levels: Array=s["queue_levels"]
	for i in range(begin,end):
		var p: Dictionary=players[i]
		var id:=Accounts.owner_id(str(p.get("id","")))
		if id.is_empty() or id=="you" or seen.has(id) or bool(p.get("faceit_no_account",false)) or p.has("retired_day") or bool(p.get("retired",false)) or retired.has(id): continue
		seen[id]=true
		var member:=Vector2i.ZERO
		if live.has(id) or (phase=="PLAYING" and reserved.has(id)):
			in_match+=1
			member.x=3
		elif reserved.has(id):
			accepting+=1
			member.x=4
		elif not Moderation.banned(career,id,day) and Activity.can_play(career,p,day,minute):
			available+=1
			member.x=1
			if queue.has(id) or party.has(id):
				searching+=1
				var elo:=int(p.get("elo",650))
				member=Vector2i(2,elo)
				elo_bands[queue_elo_band(elo)]+=1
				queue_levels[level(elo)-1]+=1
		if track: members[id]=member
	s["available"]=available
	s["in_match"]=in_match
	s["accepting"]=accepting
	s["searching"]=searching

static func _online_finish(career: Dictionary,s: Dictionary) -> Dictionary:
	var available:=int(s["available"])
	var in_match:=int(s["in_match"])
	var accepting:=int(s["accepting"])
	var searching:=int(s["searching"])
	var phase:=str(s["phase"])
	var elo_bands: Array=s["queue_elo_bands"].duplicate()
	var queue_levels: Array=s["queue_levels"].duplicate()
	var self_online:=int(Accounts.signed_in(career))
	var self_match:=int(self_online>0 and phase=="PLAYING")
	var self_offer:=int(self_online>0 and phase=="OFFER")
	if self_online>0 and phase=="SEARCHING":
		searching+=1
		var own_elo:=int(career.get("elo",650))
		elo_bands[queue_elo_band(own_elo)]+=1
		queue_levels[level(own_elo)-1]+=1
	return {"online":available+in_match+accepting+self_online,"available":available,"in_session":in_match+accepting,"self":self_online,"in_match":in_match+self_match,"accepting":accepting+self_offer,"searching":searching,"queue_elo_bands":elo_bands,"queue_levels":queue_levels}

static func online_snapshot(career: Dictionary) -> Dictionary:
	var s:=_online_context(career)
	var players: Array=career.get("faceit_players",[])
	_online_scan(career,players,0,players.size(),s)
	return _online_finish(career,s)

static func online_snapshot_cooperative(career: Dictionary,tree: SceneTree) -> Dictionary:
	var s:=_online_context(career)
	var players: Array=career.get("faceit_players",[])
	var slice_started:=Time.get_ticks_usec()
	for begin in range(0,players.size(),16):
		_online_scan(career,players,begin,mini(begin+16,players.size()),s)
		if Time.get_ticks_usec()-slice_started>=4000:
			await tree.process_frame
			slice_started=Time.get_ticks_usec()
	return _online_finish(career,s)

# Main-account rating for the owner-level queue, not a promise of lobby compatibility.
static func queue_elo_band(elo: int) -> int:
	if elo<1000: return 0
	if elo<2000: return 1
	if elo<3000: return 2
	return 3

# A runtime projection for the UI, never saved and never read by matchmaking.
# Keep the owner contribution, not a second NPC state machine. Queue and lobby
# events change only affected owners; time-dependent gates are reconciled on
# committed clock boundaries using exactly the original availability predicate.
static func _projection_context(career: Dictionary) -> Dictionary:
	var s:=_online_context(career)
	# Queue entries are mutable; only membership matters for this projection.
	s["queue"]=s["queue"].duplicate()
	s["members"]={}
	var roster: Array=career.get("faceit_players",[])
	s["roster_size"]=roster.size()
	s["roster"]=roster
	return s

static func online_projection(career: Dictionary) -> Dictionary:
	var s:=_projection_context(career)
	var players: Array=career.get("faceit_players",[])
	_online_scan(career,players,0,players.size(),s)
	return s

static func online_projection_cooperative(career: Dictionary,tree: SceneTree,current: Callable=Callable()) -> Dictionary:
	var s:=_projection_context(career)
	var players: Array=career.get("faceit_players",[])
	var started:=Time.get_ticks_usec()
	for begin in range(0,players.size(),16):
		_online_scan(career,players,begin,mini(begin+16,players.size()),s)
		if Time.get_ticks_usec()-started>=4000:
			await tree.process_frame
			# A navigation-only reader can become stale while yielding. The
			# authoritative calendar call supplies no guard and always finishes.
			if current.is_valid() and not current.call(): return {}
			started=Time.get_ticks_usec()
	return s

static func projection_population(career: Dictionary,s: Dictionary) -> Dictionary:
	return _online_finish(career,s)

static func _projection_contribution(s: Dictionary,row: Vector2i,delta: int) -> void:
	match row.x:
		1,2:
			s["available"]+=delta
			if row.x==2:
				s["searching"]+=delta
				s["queue_elo_bands"][queue_elo_band(row.y)]+=delta
				s["queue_levels"][level(row.y)-1]+=delta
		3: s["in_match"]+=delta
		4: s["accepting"]+=delta

# Called after a committed queue/lobby mutation at the same game minute.
# Membership changes are the event payload. Recheck affected owners with the
# normal scanner and subtract their previous contribution before adding the new.
static func online_projection_events(career: Dictionary,previous: Dictionary) -> Dictionary:
	var s:=_projection_context(career)
	if previous.is_empty() or int(previous.get("day",-1))!=int(s["day"]) or int(previous.get("minute",-1))!=int(s["minute"]) or int(previous.get("roster_size",-1))!=int(s["roster_size"]) or not is_same(previous.get("roster"),s["roster"]):
		return online_projection(career)
	var changed: Dictionary={}
	for field in ["queue","party","reserved","live"]:
		var old: Dictionary=previous[field]
		var current: Dictionary=s[field]
		for id in old:
			if not current.has(id): changed[id]=true
		for id in current:
			if not old.has(id): changed[id]=true
	if previous["phase"]!=s["phase"]:
		for id in previous["reserved"]: changed[id]=true
		for id in s["reserved"]: changed[id]=true
	# Keep the NPC-only counters; _online_finish adds the signed-in human
	# and copies the level arrays so repeated reads cannot accumulate the player.
	for field in ["available","in_match","accepting","searching"]:
		s[field]=previous[field]
	# Copy-on-write: no mutation of a previously published projection. A no-op
	# event can share the previous containers because subsequent writes detach.
	for field in ["queue_elo_bands","queue_levels","members"]:
		s[field]=previous[field] if changed.is_empty() else previous[field].duplicate()
	var members: Dictionary=s["members"]
	for raw in changed:
		var id:=str(raw)
		if id=="you" or id.is_empty(): continue
		var old_row: Vector2i=members.get(id,Vector2i.ZERO)
		_projection_contribution(s,old_row,-1)
		members.erase(id)
		var person:=Accounts.owner(career,id)
		if person.is_empty(): continue
		# A fresh seen set ensures the normal scanner will count this owner
		# once and reject retired or account-less people just like reconciliation.
		_online_scan(career,[person],0,1,s)
	return s

static func online_count(career: Dictionary) -> int:
	return int(online_snapshot(career)["online"])

static func role_coverage(team: Array) -> int:
	var seen := {}
	for p in team:
		seen[str(p.get("preferred_role", "ENTRY"))] = true
	return seen.size()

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

static func community_for(id: String) -> String:
	return COMMUNITIES[absi(id.hash()) % COMMUNITIES.size()]

static func join_community(career: Dictionary, name: String) -> bool:
	if not name.is_empty() and not name in COMMUNITIES:
		return false
	if social(career)["qualification"].get("status", "") == "ACTIVE" and name != social(career)["community"]:
		return false
	social(career)["community"] = name
	return true

static func start_qualification(career: Dictionary) -> bool:
	var s := social(career)
	var q: Dictionary = s["qualification"]
	if str(s["community"]).is_empty() or int(career["elo"]) < 1400 or int(career["matches"]) < 15:
		return false
	if q.get("status", "") == "ACTIVE" or int(q.get("season", 0)) == season_number(career):
		return false
	s["qualification"] = {"status": "ACTIVE", "season": season_number(career), "played": 0, "wins": 0, "identity_version":1}
	QualificationIdentity.begin(career,"you",QualificationIdentity.active_uid(career),season_number(career),int(career["day"]))
	return true

static func advance_qualification(career: Dictionary, won: bool,result: Dictionary={}) -> void:
	var s := social(career)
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

static func visible_chat(career: Dictionary, team: Array, line: String) -> bool:
	for p in team:
		var id := str(p["id"])
		if id != "you" and line.begins_with(str(p["name"]) + ":"):
			return not is_muted(career, id) and not is_blocked(career, id) and personality(id) != "SILENT"
	return true


# A standout opponent can become a teammate, a sparring rival, or simply
# send praise. One reaction per match and the existing daily social budget.
# A rare actual inbox message after a completed game, respecting account limits.
static func maybe_special_match_message(c: Dictionary,result: Dictionary,impression: Dictionary,rng: RandomNumberGenerator) -> Dictionary:
	if not Accounts.signed_in(c) or result.get("rounds",[]).size()<12: return {}
	var s := social(c)
	var id := Special.ID
	var day := int(c.get("day",1))
	if _blocked(s,id) or id in s["muted"] or int(s["social_offer_count"])>=2 or day<int(s["opponent_contact_until"].get(id,0)): return {}
	var lobby: Dictionary=result.get("lobby",{})
	var enemy := false
	var met := false
	for p in lobby.get("theirs",[]):
		if str(p.get("id",""))==id:
			enemy=true
			met=true
			break
	if not met:
		for p in lobby.get("ours",[]):
			if str(p.get("id",""))==id:
				met=true
				break
	if not met: return {}
	var won := bool(result.get("won",false))
	var strong := float(impression.get("impact",0.0))>=0.65
	var chance := (0.32 if not won else 0.18) if enemy else 0.10
	if strong and enemy: chance=maxf(chance,0.38)
	if rng.randf()>=chance: return {}
	var topic: String
	if enemy:
		topic="RESPECT" if strong else ("ENEMY_LOSS" if won else "ENEMY_WIN")
	else:
		topic="ALLY_WIN" if won else "ALLY_LOSS"
	var message := Dialogue.emit(c,s,id,"PRAISE" if strong else ("WIN" if (won != enemy) else "LOSS"),"SPECIAL_MATCH")
	if message.is_empty(): return {}
	message["reply"]=Special.match_voice(topic,rng.randi())
	message["reaction_kind"]="MESSAGE"
	var thread: Array=s["dm_threads"].get(id,[])
	thread.push_front(message.duplicate(true))
	while thread.size()>60: thread.pop_back()
	s["dm_threads"][id]=thread
	s["opponent_contact_until"][id]=day+Special.MATCH_MESSAGE_COOLDOWN
	s["social_offer_count"]=int(s["social_offer_count"])+1
	s["last_invite_day"]=day
	return {"id":id,"type":"MESSAGE","reason":"MATCH REACTION"}

static func maybe_opponent_reaction(c: Dictionary,result: Dictionary,impression: Dictionary,rng: RandomNumberGenerator) -> Dictionary:
	if not Accounts.signed_in(c): return {}
	var stats := OpponentReactions.standout(result)
	if stats.is_empty(): return {}
	var s := social(c)
	if int(s["social_offer_count"])>=2: return {}
	var day := int(c.get("day",1))
	var candidates: Array = []
	for enemy in result.get("lobby",{}).get("theirs",[]):
		var id := str(enemy.get("id",""))
		var p := contact_profile(c,id)
		if id.is_empty() or id=="you" or p.is_empty() or p.has("retired_day") or _blocked(s,id) or id in s["muted"] or Moderation.banned(c,id,day) or day<int(s["opponent_contact_until"].get(id,0)) or day<int(s["invite_cooldown"].get(id,0)) or id in s["invites"] or s["duel_offers"].has(id): continue
		var b := Dialogue.bond(s,id)
		var traits := Dialogue.traits(id)
		var duels := int(impression.get("duel_wins",{}).get(id,0))
		var interest := clampf(0.035+maxf(0.0,float(impression.get("impact",0.0)))*0.065+minf(0.12,duels*0.022)+float(traits["sociability"])*0.0007+(0.055 if stats["exceptional"] else 0.0)-float(b["tension"])*0.0015,0.0,0.32)
		if Special.is_identity(Accounts.owner_id(id)): interest*=0.70
		if interest<=0.0: continue
		candidates.append({"id":id,"weight":interest,"duels":duels})
	if candidates.is_empty(): return {}
	var total := 0.0
	for entry in candidates: total+=float(entry["weight"])
	if rng.randf()>=minf(0.55,total): return {}
	var pick := rng.randf()*total
	var target: Dictionary = candidates[-1]
	for entry in candidates:
		pick-=float(entry["weight"])
		if pick<=0.0: target=entry; break
	var id := str(target["id"])
	var p := contact_profile(c,id)
	var b := Dialogue.bond(s,id)
	var tone := OpponentReactions.tone(Dialogue.style(id))
	var compatible := party_rating_compatible(c,p) or mixed_friend_day(c,s,id)
	var party_ok: bool = compatible and int(b["trust"])>20 and int(b["tension"])<55 and s["invites"].size()<3
	var duel_ok: bool = Accounts.owner_id(id)==id and s["duel_offers"].size()<2 and int(stats["kills"])>=(25 if MatchFormat.version_of(result)>=MatchFormat.CURRENT else 20) and float(stats["kpr"])>=0.95 and int(b["tension"])<75
	var duel_chance := 0.22+0.12*tone+minf(0.15,float(target["duels"])*0.025)
	if Special.is_identity(id):
		duel_chance=0.68
		party_ok=party_ok and float(b["trust"])>=85.0
	var roll := rng.randf()
	var kind := "DUEL" if duel_ok and roll<duel_chance else ("PARTY" if party_ok and roll<0.88 else "MESSAGE")
	var variant := tone*512+rng.randi_range(0,511)
	var reply := {"ru":OpponentReactions.render(kind,variant,"ru"),"en":OpponentReactions.render(kind,variant,"en")}
	if Special.is_identity(id) and kind!="PARTY": reply=Special.match_voice("DUEL" if kind=="DUEL" else "RESPECT",variant)
	var message := Dialogue.emit(c,s,id,"PRAISE","OPPONENT_MATCH")
	if message.is_empty(): return {}
	message["reply"]=reply
	message["reaction_kind"]=kind
	message["reaction_variant"]=variant
	var thread: Array = s["dm_threads"].get(id,[])
	thread.push_front(message.duplicate(true))
	while thread.size()>60: thread.pop_back()
	s["dm_threads"][id]=thread
	# A reply is an actual message in the inbox, not a random chat bubble.
	s["opponent_contact_until"][id]=day+3
	s["social_offer_count"]=int(s["social_offer_count"])+1
	s["last_invite_day"]=day
	if kind=="PARTY":
		s["invites"].append(id)
		s["invite_expiry"][id]=day+1
		s["opponent_party_offers"][id]={"day":day,"kills":stats["kills"],"rating":stats["rating"]}
		if not id in s["friends"]: s["requeue_offers"][id]=day
	elif kind=="DUEL":
		s["duel_offers"][id]={"day":day,"expires":day+2,"mode":"RIFLE","kills":stats["kills"],"rating":stats["rating"]}
	return {"id":id,"type":kind,"reason":"RESPECTS YOU AS AN OPPONENT"}

# Explicitly record the NPC response instead of silently dropping a challenge.
static func conflict_duel(c: Dictionary,id: String,round_no: int,willing: bool) -> Dictionary:
	var s := social(c)
	var day := int(c.get("day",1))
	var answer := {"id":id,"round":round_no,"day":day,"status":"UNAVAILABLE","expires":day+2}
	var p := Accounts.owner(c,id)
	if id.is_empty() or id=="you" or Accounts.owner_id(id)!=id or p.is_empty() or p.has("retired_day") or _blocked(s,id) or id in s["muted"] or Moderation.banned(c,id,day):
		return answer
	if s["duel_offers"].has(id):
		answer["status"]="ACCEPTED"
		answer["expires"]=int(s["duel_offers"][id].get("expires",day+2))
		return answer
	if not willing:
		answer["status"]="REFUSED"
		return answer
	if s["duel_offers"].size()>=2:
		answer["status"]="LIMIT"
		return answer
	s["duel_offers"][id]={"day":day,"expires":day+2,"mode":"RIFLE","kills":0,"rating":0.0,"source":"MATCH_CONFLICT"}
	answer["status"]="ACCEPTED"
	return answer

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

static func close_duel_offer(c: Dictionary,id: String,outcome: String) -> void:
	var s := social(c)
	if not s["duel_offers"].has(id): return
	s["duel_offers"].erase(id)
	_mark_duel_outcome(c,id,outcome)

static func duel_offer_reason(c: Dictionary,id: String) -> String:
	var s := social(c)
	if not Accounts.signed_in(c) or not s["duel_offers"].has(id): return "INVITATION EXPIRED"
	var p := contact_profile(c,id)
	var day := int(c.get("day",1))
	if p.is_empty() or p.has("retired_day") or _blocked(s,id) or id in s["muted"] or Moderation.banned(c,id,day): return "PLAYER UNAVAILABLE"
	if presence(c,id) not in ["ONLINE","TRAINING"]: return "PLAYER UNAVAILABLE"
	if not Activity.can_train_aim(c,p,day,int(c.get("calendar",{}).get("minute",queue_hour(c)*60))): return "PLAYER UNAVAILABLE"
	return ""

static func decline_duel_offer(c: Dictionary,id: String) -> bool:
	var s := social(c)
	if not s["duel_offers"].has(id): return false
	close_duel_offer(c,id,"CANCELLED")
	s["opponent_contact_until"][id]=int(c.get("day",1))+5
	return true

static func maybe_invite(career: Dictionary, id: String, won: bool, rng: RandomNumberGenerator, rival: bool = false) -> void:
	var s := social(career)
	var day := int(career["day"])
	if _blocked(s,id) or id in s["muted"] or int(s["social_offer_count"]) >= 2 or day < int(s["invite_cooldown"].get(id,0)) or s["duel_offers"].has(id) or day<int(s["opponent_contact_until"].get(id,0)):
		return
	var current := _memory(career,s,id)
	var interest := _interest(career,s,id)
	var kind := personality(id)
	var chance := clampf(interest*0.14 + maxf(0.0,current)*0.18 + (0.025 if won else 0.0),0.0,0.36)
	if kind == "TOXIC":
		chance *= 0.6
	if rival:
		chance *= 0.22
	if Special.is_identity(Accounts.owner_id(id)): chance*=0.12
	var friend: bool = id in s["friends"]
	# Good games can produce a play-again offer before either side adds a friend.
	var p := contact_profile(career,id)
	var compatible: bool = not p.is_empty() and (party_rating_compatible(career,p) or mixed_friend_day(career,s,id))
	var bond := Dialogue.bond(s,id)
	var can_requeue: bool = presence(career,id) in ["ONLINE","ON BREAK"] and not rival and compatible and int(bond["trust"]) > 20 and int(bond["tension"]) < 80 and not id in s["invites"] and s["invites"].size() < 3 and (friend or current >= 0.28 or Respect.score(career,{},-1,true)>=55.0)
	if can_requeue and rng.randf() < chance*(1.15 if friend else 0.75):
		s["invites"].append(id)
		s["invite_expiry"][id] = day+1
		if not friend:
			s["requeue_offers"][id] = day
		s["social_offer_count"] = int(s["social_offer_count"])+1
		s["last_invite_day"] = day
		return
	if friend:
		return
	var open_incoming := 0
	for request in s["friend_requests"].values():
		open_incoming += int(request.get("status","") == "INCOMING")
	var status := str(s["friend_requests"].get(id,{}).get("status",""))
	if open_incoming < 3 and status not in ["PENDING","INCOMING"] and day >= int(s["friend_cooldown"].get(id,0)) and _friend_reason(career,s,id).is_empty() and rng.randf() < chance*minf(1.0,interest*2.0):
		s["friend_requests"][id] = {"status":"INCOMING","direction":"IN","sent":day,"sent_minute":Dialogue.minute(career),"due":day+3,"reason":impression_label(career,id)}
		s["social_offer_count"] = int(s["social_offer_count"])+1
		s["last_invite_day"] = day

# A normal free-time invitation, not a post-match event. Use actual presence,
# real party rules, a single weighted roll and saved cooldowns.
static func process_reciprocal_invite(c: Dictionary,party: Array = []) -> bool:
	if not Accounts.signed_in(c) or party.size()>=PARTY_LIMIT: return false
	var s := social(c)
	var now := Dialogue.minute(c)
	var day := int(c.get("day",1))
	if now-int(s["reciprocal_tick"])<Reciprocity.MIN_INTERVAL or int(s["reciprocal_day"])==day:
		return false
	s["reciprocal_tick"]=now
	if int(s["social_offer_count"])>=2 or s["invites"].size()>=3: return false
	var owners := {}
	for member in party: owners[Accounts.owner_id(str(member))]=true
	var candidates: Array = s["friends"].duplicate()
	candidates.sort()
	var weighted: Array = []
	var total := 0.0
	var live := live_owners(c)
	for raw in candidates:
		var id := str(raw)
		if _blocked(s,id) or id in s["muted"] or id in s["invites"] or owners.has(Accounts.owner_id(id)) or day<int(s["invite_cooldown"].get(id,0)):
			continue
		var chance := Reciprocity.chance(s,id,day,Dialogue.bond(s,id),float(Dialogue.traits(id)["sociability"]))
		if Special.is_identity(Accounts.owner_id(id)): chance*=0.12
		if chance<=0.0: continue
		if presence(c,id,party,live) not in ["ONLINE",SharedQueue.STATUS]: continue
		var proposed := party.duplicate()
		proposed.append(id)
		if not validate_party(c,proposed).is_empty(): continue
		weighted.append([id,chance])
		total+=chance
	if weighted.is_empty(): return false
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/reciprocal-party-v1" % [Accounts.active_id(c),floori(float(now)/Reciprocity.MIN_INTERVAL)]).hash()
	if rng.randf()>=minf(0.35,total): return false
	var selected := rng.randf()*total
	var target := str(weighted[-1][0])
	for entry in weighted:
		selected-=float(entry[1])
		if selected<=0.0:
			target=str(entry[0])
			break
	s["invites"].append(target)
	s["invite_expiry"][target]=day+1
	s["invite_cooldown"][target]=day+3
	s["reciprocal_offers"][target]=now
	s["reciprocal_day"]=day
	s["social_offer_count"]=int(s["social_offer_count"])+1
	s["last_invite_day"]=day
	Reciprocity.record(s,target,"incoming",day)
	return true

static func consume_invite(career: Dictionary, id: String, accept: bool, room_available: bool) -> bool:
	var s := social(career)
	if not id in s["invites"] or (accept and (not room_available or not party_accept_reason(career,id).is_empty())):
		return false
	if accept and not id in s["friends"]:
		s["requeue_until"][id] = Dialogue.minute(career)+180
	s["invites"].erase(id)
	s["invite_expiry"].erase(id)
	s["requeue_offers"].erase(id)
	s["opponent_party_offers"].erase(id)
	var reciprocal: bool = s["reciprocal_offers"].has(id)
	s["reciprocal_offers"].erase(id)
	if id in s["friends"]:
		Reciprocity.record(s,id,"accepted" if accept else "declined",int(career["day"]))
	s["invite_cooldown"][id] = int(career["day"]) + ((2 if accept else 4) if reciprocal else (1 if accept else 3))
	return true

static func can_rate(career: Dictionary, id: String) -> bool:
	var s := social(career)
	var record: Dictionary = s["shared_matches"].get(id, {})
	return int(record.get("played", 0)) > int(s["commendations"].get(id, {}).get("last_played", 0))

static func rate_teammate(career: Dictionary, id: String, positive: bool) -> bool:
	if not can_rate(career, id):
		return false
	var s := social(career)
	var votes: Dictionary = s["commendations"].get(id, {})
	var key := "positive" if positive else "negative"
	votes[key] = int(votes.get(key, 0)) + 1
	votes["last_played"] = int(s["shared_matches"][id]["played"])
	s["commendations"][id] = votes
	return true

static func community_rank(points: int) -> String:
	return "CORE MEMBER" if points >= 100 else ("REGULAR" if points >= 30 else "NEW MEMBER")

# Direct DM duels count as familiarity, never as FACEIT matches or friendship.
# At most one unsolicited offer attempt per week; existing social limits apply.
static func record_dm_encounters(c: Dictionary,encounters: Dictionary) -> void:
	if not Accounts.signed_in(c):
		return
	var s := social(c)
	var day := int(c.get("day",1))
	var known: Dictionary = s["dm_encounters"]
	var candidate := ""
	var best := 0.0
	for id in encounters:
		if not encounters[id] is Dictionary or _blocked(s,str(id)) or id in s["muted"] or contact_profile(c,str(id)).is_empty():
			continue
		var e: Dictionary = encounters[id]
		var wins := maxi(0,int(e.get("wins",0)))
		var losses := maxi(0,int(e.get("losses",0)))
		if wins+losses<8:
			continue
		var contact: Dictionary = known.get(id,{"days":0,"wins":0,"losses":0,"last_day":-1})
		contact["wins"] = int(contact.get("wins",0))+wins
		contact["losses"] = int(contact.get("losses",0))+losses
		if int(contact.get("last_day",-1))!=day:
			contact["days"] = int(contact.get("days",0))+1
		contact["last_day"] = day
		known[id] = contact
		var rate := float(wins)/float(wins+losses)
		var person := contact_profile(c,str(id))
		var professional := Activity.category(person) in Activity.PRO_KINDS
		var familiar := int(contact["days"])>=3 and int(contact["wins"])+int(contact["losses"])>=30
		var friend_or_eligible: bool = id in s["friends"] or _friend_reason(c,s,str(id)).is_empty()
		if familiar and wins>=5 and rate>=0.45 and friend_or_eligible and int(contact.get("last_offer",-10000))<=day-30:
			var score := rate+minf(0.2,float(contact["days"])*0.02)+(0.10 if professional else 0.0)
			if score>best:
				best = score
				candidate = str(id)
	while known.size()>512:
		var oldest := ""
		for id in known:
			if oldest.is_empty() or int(known[id].get("last_day",0))<int(known[oldest].get("last_day",0)):
				oldest = str(id)
		known.erase(oldest)
	if candidate.is_empty() or day-int(s["dm_offer_day"])<14 or not s["dm_pending_offer"].is_empty():
		return
	s["dm_offer_day"] = day
	var previous := _memory(c,s,candidate)
	if previous>=0.0 and previous<0.24:
		s["impressions"][candidate] = {"day":day,"impact":0.24,"reason":"RESPECTS YOU AS AN OPPONENT","last_rating":1.0}
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/dm-encounter/%d"%[candidate,day]).hash()
	known[candidate]["last_offer"] = day
	# Very rare attempt, on a fixed two-week cooldown, shared with the
	# normal daily social cap. No reroll from opening the screen.
	var chance := clampf(0.015+_interest(c,s,candidate)*0.065,0.015,0.08)
	if rng.randf()<chance:
		s["dm_pending_offer"] = {"id":candidate,"day":day,"expires":day+3}

# Execute only after the actual calendar/presence update. A party invitation
# cannot be accepted while the person is still in DM or busy with a club.
static func process_dm_offer(c: Dictionary) -> void:
	if not Accounts.signed_in(c):
		return
	if c.get("faceit_social",{}).get("dm_pending_offer",{}).is_empty():
		return
	var s := social(c)
	var pending: Dictionary = s["dm_pending_offer"]
	var day := int(c.get("day",1))
	var id := str(pending.get("id",""))
	if day>=int(pending.get("expires",0)) or _blocked(s,id) or id in s["muted"] or contact_profile(c,id).is_empty():
		s["dm_pending_offer"] = {}
		return
	if int(s["social_offer_count"])>=2 or int(s["invite_cooldown"].get(id,0))>day:
		return
	if id in s["friends"]:
		if not party_invite_reason(c,id).is_empty() or id in s["invites"] or s["invites"].size()>=3:
			return
		s["invites"].append(id)
		s["invite_expiry"][id] = day+1
	else:
		var open := 0
		for request in s["friend_requests"].values():
			open += int(request.get("status","")=="INCOMING")
		var status := str(s["friend_requests"].get(id,{}).get("status",""))
		if open>=3 or status in ["PENDING","INCOMING"] or int(s["friend_cooldown"].get(id,0))>day or not _friend_reason(c,s,id).is_empty():
			return
		s["friend_requests"][id] = {"status":"INCOMING","direction":"IN","sent":day,"sent_minute":Dialogue.minute(c),"due":day+3,"reason":"RESPECTS YOU AS AN OPPONENT"}
	s["social_offer_count"] = int(s["social_offer_count"])+1
	s["last_invite_day"] = day
	s["dm_pending_offer"] = {}
