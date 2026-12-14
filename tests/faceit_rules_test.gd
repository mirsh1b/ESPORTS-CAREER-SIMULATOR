extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Registration = preload("res://scripts/faceit_registration.gd")

func _initialize() -> void:
	# Pure calibration checks do not require a generated world.
	for elo in range(400,4601,10):
		assert(absi(Balance.skill_elo(Balance.baseline_skill(elo))-elo)<=1)
	assert(Balance.skill_elo(32.0)==650)
	assert(Balance.skill_elo(76.0)==3000)
	var low := {"id":"fixture_low","skill":32.0,"elo":3000}
	assert(Balance.legacy_rating(low,false)==2100)
	var strong := {"id":"fixture_high","skill":90.0,"elo":2500}
	assert(Balance.legacy_rating(strong,true)<=3000)
	assert(Balance.legacy_rating({"id":"fixture","skill":32.0,"elo":650},false)==650)
	low["account_buyer"] = true
	assert(Balance.legacy_rating(low,false)==3000)
	var career := Data.fresh_career()
	World.ensure_world(career)
	assert(career["world_prehistory"]["match_count"] >= 2000)
	assert(int(career["world_prehistory"]["initial_total_elo"]) == int(career["world_prehistory"]["final_total_elo"]))
	var existing: Dictionary = career["faceit_players"][0]
	var original_elo := int(existing["elo"])
	existing["elo"] = 1234
	World.ensure_world(career)
	assert(int(existing["elo"]) == 1234, "Existing career must not be reseeded.")
	existing["elo"] = original_elo
	var winners: Array = []
	var losers: Array = []
	for i in range(5):
		winners.append({"id": "w%d" % i, "elo": 600})
		losers.append({"id": "l%d" % i, "elo": 400 if i == 0 else 410})
	for delta in [25, -25, 1, -1]:
		var changes := Balance.npc_deltas(winners, losers, delta)
		var total := 0
		for p in winners + losers:
			var change := int(changes[p["id"]])
			total += change
			assert(int(p["elo"]) + change >= 400)
		assert(total == 0, "NPC-only Elo must be conserved.")
	assert(int(Balance.npc_deltas(winners, losers, 25)["w0"]) == 8)
	print("BALANCE initial bands: ", Balance.snapshot(career["faceit_players"]))
	assert(Rules.level(500)==1 and Rules.level(501)==2)
	assert(Rules.level(750)==2 and Rules.level(751)==3)
	assert(Rules.level(2000)==9 and Rules.level(2001)==10)
	assert(Rules.label(3000)=="ELITE")
	assert(bool(career["elo_balance_v2"]))
	var migration := career.duplicate(true)
	migration["elo_balance_v2"] = false
	var victim: Dictionary = migration["faceit_players"][0]
	victim["elo"] = 3900
	var previous_history: Array = victim["history"].duplicate(true)
	var own_elo := int(migration["elo"])
	var expected_elo := Balance.legacy_rating(victim,false)
	World._rebalance_existing(migration)
	assert(int(victim["elo"])==expected_elo and victim["history"]==previous_history)
	assert(int(migration["elo"])==own_elo)
	World._rebalance_existing(migration)
	assert(int(victim["elo"])==expected_elo)
	var friends: Array = Rules.social(career)["friends"]
	assert(friends.size()==4)
	Rules.set_friend(career, "npc_0040", true)
	assert(not Rules.is_friend(career, "npc_0040"), "Unencountered NPC cannot become an instant friend.")
	Rules.set_friend(career, "npc_0040", false)
	assert(not Rules.is_friend(career, "npc_0040"))
	var season := Rules.sync_season(career)
	assert(int(season["number"])==1)
	career["elo"] = 700
	assert(Rules.season_gain(career, World.player_profile(career))==50)
	career["day"] = 182
	assert(int(Rules.sync_season(career)["number"]) == 1 and Rules.season_days_left(career) == 1)
	assert(Rules.reset_elo(650) == 650 and Rules.reset_elo(2999) == 2999 and Rules.reset_elo(3000) == 3000 and Rules.reset_elo(3001) == 3000 and Rules.reset_elo(4000) == 3000 and Rules.reset_elo(10000) == 3000)
	career["elo"] = 4700
	var high: Dictionary = career["faceit_players"][8]
	high["elo"] = 4100
	var high_before := int(high["elo"])
	var alias: Dictionary = Accounts.state(career)["npc"].values()[0]
	alias["elo"] = 3900
	var before_reset := Balance.snapshot(career["faceit_players"])
	var elite_before_reset := 0
	for npc in career["faceit_players"]:
		elite_before_reset += int(int(npc["elo"]) >= 3000)
	# Fund this fixture explicitly; registration is now a paid action.
	career["pro_career"]["balance"] = Registration.FEE
	assert(Accounts.create(career, "season_alt_test"))
	assert(int(career["pro_career"]["balance"]) == 0)
	Rules.sync_season(career)
	career["elo"] = 2500
	career["day"] = 183
	var next := Rules.sync_season(career)
	assert(int(career["elo"]) == 2500)
	assert(int(alias["elo"]) == 3000)
	for npc in career["faceit_players"]:
		assert(int(npc["elo"]) <= 3000)
	for npc in Accounts.state(career)["npc"].values():
		assert(int(npc["elo"]) <= 3000)
	assert(int(Accounts.value(career, "main", "elo")) == 3000)
	assert(int(high["elo"]) == Rules.reset_elo(high_before))
	assert(int(career["faceit_season_clock"]["resets"]) == 1)
	assert(Accounts.switch(career, "main"))
	next = Rules.sync_season(career)
	assert(int(career["elo"]) == 3000 and int(career["faceit_season_clock"]["resets"]) == 1)
	assert(int(next["archive"][0]["elo"]) == 4700 and int(next["archive"][0]["reset_elo"]) == 3000)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(career))
	Rules.sync_season(restored)
	assert(int(restored["elo"]) == 3000 and int(restored["faceit_season_clock"]["resets"]) == 1)
	assert(int(Balance.snapshot(career["faceit_players"])["total_elo"]) <= int(before_reset["total_elo"]))
	var legacy := Data.fresh_career()
	legacy["day"] = 270
	legacy["elo"] = 3200
	legacy["faceit_season"] = {"number": 3, "own_start": 3000, "matches_start": 0, "npc_start": {}, "archive": [{"number": 2, "elo": 3000}]}
	assert(int(Rules.sync_season(legacy)["number"]) == 3)
	assert(int(legacy["elo"]) == 3200)
	assert(Rules.season_gain(legacy, {"id": "you", "elo": 3200}) == 200)
	assert(int(legacy["faceit_season_clock"]["resets"]) == 0)
	career["elo"] = 700
	assert(int(next["number"])==2 and next["archive"].size()==1)
	assert(Rules.season_gain(career, World.player_profile(career))==-2300)
	career["elo"] = 3000
	assert(Rules.season_gain(career, World.player_profile(career))==0)
	# Use a compatible rating for the roster/vote test, independent of NPC schedules.
	# Explicit cold party ratings: generated starter Elo varies with engine changes.
	var social_fixture := Rules.social(career)
	for id in friends:
		Accounts.owner(career,str(id))["elo"] = 1801
		var relation := Rules.Dialogue.bond(social_fixture,str(id))
		relation["trust"] = 40
		relation["tension"] = 0
	career["elo"] = 700
	var trio:=friends.slice(0,2)
	assert(not Rules.validate_party(career,trio).is_empty(), "Low-Elo player cannot queue with an incompatible cold party.")
	assert(Rules.NPCParties.rating_compatible(0,1000))
	assert(not Rules.NPCParties.rating_compatible(0,1001))
	assert(Rules.NPCParties.rating_compatible(1500,2500))
	assert(not Rules.NPCParties.rating_compatible(1500,2501))
	assert(not Rules.NPCParties.rating_compatible(4000,1999))
	assert(Rules.NPCParties.rating_compatible(2000,4000))
	assert(Rules.NPCParties.rating_compatible(4000,2000))
	career["elo"] = 1000
	career["calendar"] = {"minute":19*60}
	assert(Rules.validate_party(career,trio).is_empty(), "Compatible party fixture must pass anti-boosting.")
	for oversized in [friends.slice(0,3),friends]:
		assert(Rules.validate_party(career,oversized)=="PARTY FULL")
		assert(Rules.queue_party_reason(career,oversized)=="PARTY TOO LARGE")
		assert(World.make_lobby(career,oversized,"MIRAGE",22).is_empty())
	var lobby: Dictionary = World.make_lobby(career,trio,"MIRAGE",22)
	assert(not lobby.is_empty(), "Compatible party must produce a lobby.")
	assert(lobby["ours"].size()==5 and lobby["theirs"].size()==5)
	for i in range(trio.size()):
		assert(lobby["ours"][i+1]["id"]==trio[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	Rules.vote(lobby, "ANCIENT", "POLAND", rng)
	var map_total := 0
	var server_total := 0
	for count in lobby["map_votes"].values():
		map_total += int(count)
	for count in lobby["server_votes"].values():
		server_total += int(count)
	assert(map_total==10 and server_total==10)
	assert(lobby["map"] in Rules.MAPS and lobby["server"] in Rules.SERVERS)
	var replay := World.rematch(career, lobby)
	assert(not replay.is_empty())
	for side in ["ours","theirs"]:
		for i in range(5):
			assert(replay[side][i]["id"]==lobby[side][i]["id"])
	assert(World.profile(career, "npc_0040")["id"]=="npc_0040")
	var elite := 0
	for p in career["faceit_players"]:
		elite += int(int(p["elo"])>=3000)
	assert(elite > 0 and elite == elite_before_reset, "Season reset must preserve the elite threshold population.")
	var s := Rules.social(career)
	career["calendar"]["minute"] = 3*60
	var night := Rules.online_count(career)
	career["calendar"]["minute"] = 19*60
	assert(Rules.online_count(career) > night)
	var teammate := str(lobby["ours"][1]["id"])
	Rules.set_restriction(career, teammate, "blocked", true)
	assert(not Rules.is_friend(career, teammate))
	assert(World.rematch(career, lobby).is_empty())
	assert(World.make_lobby(career,[teammate],"MIRAGE",22,999999).is_empty())
	var new_lobby := World.make_lobby(career, [], "MIRAGE", 22, 999999)
	assert(not new_lobby.is_empty())
	for p in new_lobby["ours"] + new_lobby["theirs"]:
		assert(p["id"] != teammate)
		assert(p["id"] == "you" or Rules.available(career,str(p["id"]),int(career["day"]),19*60))
	Rules.set_restriction(career, teammate, "blocked", false)
	Rules.set_restriction(career, teammate, "muted", true)
	assert(not Rules.visible_chat(career, lobby["ours"], str(lobby["ours"][1]["name"]) + ": hello"))
	Rules.after_match(career, {"lobby": lobby, "won": true, "map": "MIRAGE"})
	assert(int(s["shared_matches"][teammate]["played"]) == 1)
	assert(int(s["shared_matches"][teammate]["wins"]) == 1)
	assert(Rules.rate_teammate(career, teammate, true))
	assert(not Rules.rate_teammate(career, teammate, false))
	# A muted contact cannot retain a pending invitation.
	s["invites"].append(teammate)
	s["invite_expiry"][teammate] = int(career["day"]) + 3
	assert(not Rules.consume_invite(career, teammate, true, false))
	assert(not teammate in s["invites"])
	Rules.set_restriction(career, teammate, "muted", false)
	s["invites"].append(teammate)
	s["invite_expiry"][teammate] = int(career["day"]) + 3
	assert(not Rules.consume_invite(career, teammate, true, false))
	assert(teammate in s["invites"])
	assert(not Rules.consume_invite(career, teammate, true, true))
	assert(Rules.consume_invite(career, teammate, false, true))
	var accepted_friend := str(friends[1])
	# Find a genuinely available moment rather than forcing an invitation through.
	var found_slot := false
	for candidate_day in range(int(career["day"]),int(career["day"])+28):
		career["day"] = candidate_day
		for hour in range(24):
			career["calendar"]["minute"] = hour*60
			if Rules.available(career,accepted_friend,candidate_day,hour*60):
				found_slot = true
				break
		if found_slot:
			break
	assert(found_slot)
	s["invites"].append(accepted_friend)
	s["invite_expiry"][accepted_friend] = int(career["day"])+1
	assert(Rules.consume_invite(career,accepted_friend,true,true))
	assert(Rules.season_reward(10, 5, 2000) == "TOP 10" and Rules.season_reward(10, 1, 2000) == "SEASON CHAMPION")
	career["elo"] = 1400
	career["matches"] = 15
	assert(Rules.join_community(career, "OPEN MIX"))
	assert(Rules.start_qualification(career))
	assert(not Rules.join_community(career, "NIGHT OWLS"))
	for won in [true, false, true, false, true]:
		Rules.advance_qualification(career, won)
	assert(s["qualification"]["status"] == "QUALIFIED")
	assert(int(s["qualification_titles"]) == 1 and not Rules.start_qualification(career))
	print("PASS: levels, season rollover, friendship, full party, voting, rematch, population, online, block, mute, shared history and qualification.")
	quit()
