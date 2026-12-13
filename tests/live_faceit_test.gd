extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Live = preload("res://scripts/live_faceit.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const Batch = preload("res://scripts/npc_match_batch.gd")


# JSON can restore integral numbers as floats. Do not ignore actual
# scoreboard differences or introduce approximate comparisons.
func same_saved_value(expected: Variant,actual: Variant) -> bool:
	if expected is Dictionary:
		if not actual is Dictionary or expected.size()!=actual.size(): return false
		for key in expected:
			if not actual.has(key) or not same_saved_value(expected[key],actual[key]): return false
		return true
	if expected is Array:
		if not actual is Array or expected.size()!=actual.size(): return false
		for i in range(expected.size()):
			if not same_saved_value(expected[i],actual[i]): return false
		return true
	if typeof(expected)!=typeof(actual):
		if not ((expected is int and actual is float) or (expected is float and actual is int)): return false
		return is_finite(float(expected)) and is_finite(float(actual)) and absf(float(expected))<=9007199254740991.0 and float(expected)==float(actual)
	return expected==actual

func check_follow_identity() -> void:
	var live := Live.new()
	var c := {"live_faceit":{"following":["npc_0001"]}}
	var original := {"_identity_at_start":{"npc_0001":{"slot":"npc_0001","account_uid":"faceit_primary_npc_0001"}}}
	var alias := {"_identity_at_start":{"npc_alt_0001_1":{"slot":"npc_alt_0001_1","account_uid":"separate_alias_uid"}}}
	var replacement := {"_identity_at_start":{"npc_0001":{"slot":"npc_0001","account_uid":"replacement_uid"}}}
	var transferred := {"_identity_at_start":{"npc_alt_0002_1":{"slot":"npc_alt_0002_1","account_uid":"faceit_primary_npc_0001"}}}
	assert(live.is_following(c,"npc_0001",original))
	assert(not live.is_following(c,"npc_alt_0001_1",alias))
	assert(not live.is_following(c,"npc_0001",replacement))
	assert(live.is_following(c,"npc_alt_0002_1",transferred))
	assert(not live.is_following(c,"npc_0001",{"ours":[],"theirs":[]}))
	live.toggle_follow(c,"npc_alt_0001_1",alias)
	assert(live.is_following(c,"npc_alt_0001_1",alias))
	live.toggle_follow(c,"npc_0001",original)
	assert(not live.is_following(c,"npc_alt_0002_1",transferred))
	assert(live.is_following(c,"npc_alt_0001_1",alias))
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c,"",true,true))
	assert(live.is_following(restored,"npc_alt_0001_1",alias))
	assert(not live.is_following(restored,"npc_0001",original),"Migration must not rerun and resurrect an unfollow")

func _initialize() -> void:
	check_follow_identity()
	var c := Data.fresh_career()
	World.ensure_world(c)
	var night_world: Dictionary = c.duplicate(true)
	var night := Live.new()
	night_world["calendar"] = {"minute":120}
	for p in night_world["faceit_players"]:
		p["condition"]["fatigue"] = 0.0
		p.erase("npc_activity")
	night.ensure(night_world,1,2,[],120)
	night_world.calendar.minute=123
	night.ensure(night_world,1,2,[],123)
	assert(not night.top_games(night_world).is_empty(),"Night queue must create a real lobby with rested eligible players.")
	var overnight: Dictionary = night.top_games(night_world)[0]
	for p in overnight["lobby"]["ours"]+overnight["lobby"]["theirs"]:
		assert(Activity.scheduled_at(p,1,123))
	night.advance(night_world,123,9)
	assert(int(overnight["rounds"])==3 and night.match_result(overnight)["rounds"].size()==3)
	Rules.social(c)["queue_hour"] = 19
	c["calendar"] = {"minute":1140}
	var live := Live.new()
	live.ensure(c, 1, 19, ["npc_0000"])
	c.calendar.minute=1143
	live.ensure(c,1,19,["npc_0000"],1143)
	assert(not live.all_games(c).is_empty())
	var seen := World.live_ids(c)
	assert(seen.size() == live.all_games(c).size()*10 and not seen.has("npc_0000"))
	var unique := {}
	for id in seen:
		assert(not unique.has(id))
		assert(not Queue.queued(c,str(id)),"A live player must leave the shared queue")
		unique[id] = true
	assert(int(Queue.state(c)["matched"])==seen.size())
	assert(int(Queue.state(c)["offers"])>=live.all_games(c).size())
	var games := live.top_games(c)
	var serial := int(live.state(c)["serial"])
	live.ensure(c,1,19,["npc_0000"],1143)
	assert(int(live.state(c)["serial"])==serial)
	assert(live.feed(c,"ALL").size()==games.size())
	for i in range(1, games.size()):
		var a: Dictionary = games[i-1]["lobby"]
		var b: Dictionary = games[i]["lobby"]
		assert(float(a["our_avg"]) + float(a["enemy_avg"]) >= float(b["our_avg"]) + float(b["enemy_avg"]))
	# LIVE no longer has a separate random global-range path.
	for room in live.all_games(c):
		var lobby_data: Dictionary = room["lobby"]
		var center := float(lobby_data["search_center"])
		var radius := int(lobby_data["search_range"])
		assert(radius in Rules.RankedPolicy.ranges(center,19))
		for member in lobby_data["ours"]+lobby_data["theirs"]:
			assert(absf(float(member["elo"])-center)<=float(radius))
	var game: Dictionary = games[0]
	assert(int(game["lobby"]["overtime_rules_version"])==Live.Simulator.ScoreRules.CURRENT)
	assert(int(game["lobby"]["rating_model_version"])==Live.Simulator.RatingV2.CURRENT)
	assert(int(game["lobby"]["warmup_policy"])==Live.Simulator.RoundV4.WARMUP_POLICY)
	var followed := str(game["lobby"]["ours"][0]["id"])
	live.toggle_follow(c,followed,game["lobby"])
	assert(live.is_following(c,followed,game["lobby"]) and live.feed(c,"FOLLOWING").has(game))
	live.advance(c, 1143, 9)
	assert(int(game["rounds"]) == 3)
	var before := live.match_result(game)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c,"",true,true))
	var next := Live.new()
	var copy := next.find_game(restored, str(game["id"]))
	assert(int(next.match_result(copy)["our_score"]) == int(before["our_score"]))
	assert(int(next.match_result(copy)["enemy_score"]) == int(before["enemy_score"]))
	assert(next.engine(copy).overtime_rules_version==Live.Simulator.ScoreRules.CURRENT)
	assert(next.engine(copy).rating_model_version==Live.Simulator.RatingV2.CURRENT)
	assert(same_saved_value(before["scoreboard"],next.match_result(copy)["scoreboard"]),"LIVE replay scoreboard changed after exact JSON save roundtrip")
	var legacy_game: Dictionary = copy.duplicate(true)
	legacy_game["lobby"].erase("overtime_rules_version")
	legacy_game["lobby"].erase("rating_model_version")
	var legacy_live := Live.new()
	assert(legacy_live.engine(legacy_game).overtime_rules_version==Live.Simulator.ScoreRules.LEGACY)
	assert(not legacy_game["lobby"].has("overtime_rules_version"), "Legacy replay must not mutate saved rooms.")
	assert(legacy_live.engine(legacy_game).rating_model_version==Live.Simulator.RatingV2.LEGACY and not legacy_game["lobby"].has("rating_model_version"))
	var mr12_game: Dictionary = copy.duplicate(true)
	mr12_game["lobby"]["overtime_rules_version"] = Live.Simulator.ScoreRules.MR12
	assert(Live.new().engine(mr12_game).overtime_rules_version==Live.Simulator.ScoreRules.MR12)
	var lobby := World.make_lobby(c, [], "MIRAGE", 22, 999999)
	assert(not lobby.is_empty())
	for p in lobby["ours"] + lobby["theirs"]:
		assert(not seen.has(p["id"]))
	var own_elo := int(c["elo"])
	var own_matches := int(c["matches"])
	live.advance(c, 1152, 150)
	assert(not live.state(c)["recent"].is_empty())
	assert(not live.feed(c,"RECENT").is_empty())
	var counts := live.daily_counts(c,1)
	assert(int(counts["maps"])>0 and int(counts["rounds"])>=13*int(counts["maps"]))
	assert(int(live.state(c)["completed_maps"])==int(counts["maps"]))
	assert(live.top_games(c).size() <= Live.FEED_PAGE_SIZE)
	assert(int(c["elo"]) == own_elo and int(c["matches"]) == own_matches)
	var completed: Dictionary = live.state(c)["recent"][0]
	var friend_id := str(completed["lobby"]["ours"][0]["id"])
	Rules.set_friend(c, friend_id, true)
	assert(not Rules.is_friend(c, friend_id), "Watching a match must not grant friendship.")
	_test_parallel_rounds()
	print("PASS: top-five lobby ordering, no duplicated NPCs, round progression, save replay, matchmaking isolation, NPC settlement and friendship.")
	quit()

# Different engines may finish at different ticks. Every single event,
# seeded RNG draw, player state and completed result must still match.
func _test_parallel_rounds() -> void:
	var fixture: Array = []
	for i in range(10):
		fixture.append({"id":"round_probe_%d"%i,"name":"Probe%d"%i,"elo":1000+i*150,"skill":30.0+i*5})
	var serial: Array = []
	var parallel: Array = []
	for i in range(12):
		var job := Batch.job(fixture.slice(0,5),fixture.slice(5,10),["MIRAGE","NUKE","DUST2"][i%3],777+i)
		var one := Live.Simulator.new()
		var two := Live.Simulator.new()
		one.start_match({},job["map"],job["seed"],job["lobby"])
		two.start_match({},job["map"],job["seed"],job["lobby"])
		for r in range(i%5):
			one.play_round()
			two.play_round()
		serial.append(one)
		parallel.append(two)
	var live := Live.new()
	var ticks := 0
	while serial.any(func(sim): return not sim.finished):
		live._play_round_group(serial,1)
		live._play_round_group(parallel,3)
		for i in range(serial.size()):
			assert(serial[i].result==parallel[i].result,"Parallel round changed ledger")
			assert(serial[i].rng.state==parallel[i].rng.state,"Parallel round changed RNG")
			assert(serial[i].players==parallel[i].players,"Parallel round changed equipment or skill")
			assert(serial[i].finished==parallel[i].finished)
		ticks+=1
		assert(ticks<200)
	var rounds := 0
	for sim in serial: rounds+=sim.result["rounds"].size()
	print("PASS: ",serial.size()," games; ",rounds," exact rounds, RNG and player state, ",ticks," synchronized ticks")
