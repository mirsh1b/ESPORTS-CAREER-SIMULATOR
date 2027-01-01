extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
const Data = preload("res://scripts/game_data.gd")
const Cups = preload("res://scripts/tournaments.gd")
const ProStats = preload("res://scripts/pro_stats.gd")
const Pro = preload("res://scripts/pro_career.gd")
const World = preload("res://scripts/faceit_world.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Market = preload("res://scripts/club_market.gd")

# This test exercises the three-team legacy format. An unstarted fresh
# career now opts into GSL immediately. Restore an actual in-flight draw
# at each boundary, just as on loading a pre-calendar save.
func _legacy_draw(c: Dictionary,s: Dictionary,sign_player: bool=false) -> void:
	var start:=int(s.next_start)
	s.last_day=start-1
	Cups._start(s,start,c)
	assert(not Cups.Schedule.enabled(s) and s.events.size()==3)
	if sign_player:
		var p:=Pro.state(c)
		var club: Dictionary=s.events[0]
		p["contract"] = {"tag":club.teams[0],"tier":club.tier,"start":1,"end":100,"daily":20,"role":"AWP"}
		p["confidence"] = 100
		Cups.state(c)
	for offset in 4:
		c.day=start+offset
		Cups.advance(c)
		Report.day(offset+1,4,{"phase":"legacy %s edition %d"%["player" if sign_player else "world",int(s.edition)],"archive_total":s.archive.size(),"day":c.day})

func _initialize() -> void:
	var c := Data.fresh_career()
	c.world_seed=11072
	World.ensure_world(c,Callable(),false)
	c["faceit_players"][0]["country"] = "PL"
	c["single_region_migrated"] = false
	World.ensure_world(c)
	for p in c["faceit_players"]:
		assert(p["country"] == "EU")
	assert(Rules.social(c)["country"] == "EU")
	assert(Rules.SERVERS.size() == 1 and Rules.REGIONS.size() == 1)
	var s := Cups.state(c)
	# Compare the full scene and targeted lookups against the same live transfer state.
	Market.state(c)
	var expected_tags := {}
	for division in Data.scene_rosters():
		for team in division["teams"]:
			expected_tags[str(team["tag"])] = true
	var rankings := Cups.rankings(c)
	assert(rankings.size() == expected_tags.size())
	# Targeted team hydration must match the full live scene, including roster
	# IDs, team strength, tier and threshold. Do not cache stale lineups.
	var life := preload("res://scripts/living_world.gd")
	for division in life.scene(c):
		for team in division["teams"]:
			var expected: Dictionary=team.duplicate(true)
			expected["tier"]=division["tier"]
			expected["threshold"]=division["threshold"]
			assert(Pro.team(str(team["tag"]),c)==expected,"Targeted lookup differs for "+str(team["tag"]))
	for row in rankings:
		assert(expected_tags.erase(str(row["tag"])), "Missing or duplicate club in rankings.")
	assert(expected_tags.is_empty())
	_legacy_draw(c,s)
	assert(s["archive"].size() == 3)
	var after_draw:=Cups.rankings(c)
	for i in after_draw.size():
		var row:Dictionary=after_draw[i]
		var tier:="T1" if i<10 else ("T2" if i<20 else "T3")
		assert(row.tier==tier and Data.current_tier(c,row.tag)==tier)
		assert(c.living_world.clubs[row.tag].tier==tier)
		assert(c.club_market.clubs[row.tag].tier==Cups.Divisions.TIERS.find(tier))
	print("WORLD_TIER PASS tournament settlement, career, market and standings agree")
	var tracked_maps := 0
	var prize := 0
	for e in s["events"]:
		assert(e["finished"] and e["matches"].size() == 4 and e["finalists"].size() == 2)
		assert(e["champion"] != e["runner_up"])
		for series in e["matches"]:
			for played_map in series["maps"]:
				tracked_maps += 1
				assert(int(played_map["engine_version"]) == 2)
				assert(int(played_map["round_count"]) == int(played_map["a"]) + int(played_map["b"]))
		var final: Dictionary = e["matches"][3]
		assert(maxi(final["a_maps"], final["b_maps"]) == 2)
		prize += int(e["prize"])
	var recorded := ProStats.filtered(c)
	assert(recorded.size() == tracked_maps)
	var kills := 0
	var deaths := 0
	var appearances := 0
	for m in recorded:
		assert(m["rows"].size() == 10)
		assert(int(m["rounds"]) == int(m["score_a"])+int(m["score_b"]))
		for row in m["rows"]:
			kills += int(row[ProStats.K])
			deaths += int(row[ProStats.D])
	var ranked := ProStats.rankings(recorded)
	for row in ranked:
		appearances += int(row["maps"])
		assert(row["rating"] >= 0.0 and row["kast"] <= 100.0)
	assert(appearances == tracked_maps*10 and kills == deaths)
	var tier_maps := ProStats.filtered(c,0,"T1")
	assert(not tier_maps.is_empty() and tier_maps.size() < tracked_maps)
	var groups := ProStats.groups(recorded,"team")
	var total_team_maps := 0
	for group in groups:
		total_team_maps += int(group["maps"])
	assert(total_team_maps == tracked_maps*2)
	var chosen: String = str(recorded[0]["a"])
	var team_maps := ProStats.filtered(c,0,"","","",chosen)
	assert(not team_maps.is_empty())
	var team_ranked := ProStats.rankings(team_maps,1,"","rating",chosen)
	var team_appearances := 0
	for row in team_ranked:
		assert(row["teams"].size() == 1 and row["teams"].has(chosen))
		team_appearances += int(row["maps"])
	assert(team_appearances == team_maps.size()*5)
	var event_maps := ProStats.filtered(c,0,"","",str(recorded[0]["event"]))
	assert(not event_maps.is_empty())
	for row in event_maps:
		assert(row["event"] == recorded[0]["event"])
	var restored_stats: Dictionary = JSON.parse_string(JSON.stringify(c))
	var restored_ranked := ProStats.rankings(ProStats.filtered(restored_stats))
	assert(restored_ranked.size() == ranked.size())
	for i in range(ranked.size()):
		var original: Dictionary = ranked[i]
		var restored_row: Dictionary = restored_ranked[i]
		assert(original.size() == restored_row.size())
		for key in original:
			assert(restored_row.has(key))
			if original[key] is float:
				assert(is_equal_approx(float(original[key]), float(restored_row[key])), "Round-trip metric: " + str(key))
			else:
				assert(original[key] == restored_row[key], "Round-trip field: " + str(key))
	var paid := 0
	for club in s["clubs"].values():
		paid += int(club["prize"])
	assert(paid == prize)
	Cups.advance(c)
	assert(s["archive"].size() == 3)
	assert(ProStats.filtered(c).size() == tracked_maps)
	# The idle live world now switches to GSL. Restore the serialized
	# legacy state to exercise the next already-drawn legacy edition.
	assert(Cups.Schedule.enabled(s))
	c=restored_stats
	s=Cups.state(c)
	_legacy_draw(c,s)
	assert(s["archive"].size() == 6 and s["edition"] == 2)
	var player := Data.fresh_career()
	player["skill"] = 90.0
	player["elo"] = 1600
	player.world_seed=11072
	World.ensure_world(player,Callable(),false)
	var player_state:=Cups.state(player)
	_legacy_draw(player,player_state,true)
	var p := Pro.state(player)
	assert(int(p["matches"]) >= 2)
	assert(int(player["elo"]) == 1600 and int(player["matches"]) == 0)
	assert(int(Cups.state(player)["player_prize"]) > 0)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(player))
	Cups.advance(restored)
	assert(Cups.state(restored)["archive"].size() == 3)
	print("PASS: single EU region, cup schedule, BO3 final, prizes, club rankings, player appearance, no duplicate processing and save round trip.")
	quit()
