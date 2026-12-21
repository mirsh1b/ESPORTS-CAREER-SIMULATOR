extends SceneTree

const GameData = preload("res://scripts/game_data.gd")
const MatchSimulator = preload("res://scripts/match_simulator.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const SaveManagerScript = preload("res://scripts/save_manager.gd")
const Special = preload("res://scripts/special_npc.gd")


func _initialize() -> void:
	var simulator := MatchSimulator.new()
	var career: Dictionary = GameData.fresh_career()
	var checked_rounds := 0
	var overtime_count := 0

	for seed_value in range(1, 501):
		var result: Dictionary = simulator.simulate_match(career, "MIRAGE", seed_value)
		var our_score := int(result["our_score"])
		var enemy_score := int(result["enemy_score"])
		var rounds: Array = result["rounds"]

		assert(result.has("rounds"), "Match result must include a round log.")
		assert(our_score >= 13 or enemy_score >= 13, "A match must have a winner at 13+ rounds.")
		assert(our_score != enemy_score, "A match cannot finish tied.")
		assert(rounds.size() == our_score + enemy_score, "Every scored round must have a log entry.")
		assert(rounds.size() <= 220, "Overtime must always terminate.")
		assert(result["won"] == (our_score > enemy_score), "Winner flag must match the final score.")
		assert(rounds[0]["side"] != rounds[15]["side"], "Teams must switch sides after 15 regulation rounds.")

		if rounds.size() > 30:
			overtime_count += 1
			assert(rounds[29]["our_score"] == 15 and rounds[29]["enemy_score"] == 15, "Overtime must start only after 15:15.")
			var overtime_our := our_score - 15
			var overtime_enemy := enemy_score - 15
			assert(maxi(overtime_our, overtime_enemy) >= 4, "Overtime winner must reach at least four rounds.")
			assert(absi(overtime_our - overtime_enemy) >= 2, "Overtime must be won by two rounds.")
		else:
			assert(maxi(our_score, enemy_score) == 16, "MR15 regulation must finish at exactly 16 rounds.")
		checked_rounds += rounds.size()

	assert(GameData.tier_for_elo(1399) == "SEMI-PRO")
	assert(GameData.tier_for_elo(1400) == "T3")
	assert(GameData.tier_for_elo(1750) == "T2")
	assert(GameData.tier_for_elo(2100) == "T1")

	var trained_career: Dictionary = GameData.fresh_career()
	trained_career["skill"] = 95.0
	var base_wins := 0
	var trained_wins := 0
	for seed_value in range(1001, 1501):
		if simulator.simulate_match(career, "MIRAGE", seed_value)["won"]:
			base_wins += 1
		if simulator.simulate_match(trained_career, "MIRAGE", seed_value)["won"]:
			trained_wins += 1
	assert(trained_wins > base_wins, "Training must improve match outcomes over the same seed set.")

	var world_career := GameData.fresh_career()
	FaceitWorld.ensure_world(world_career)
	var table := FaceitWorld.ladder(world_career)
	assert(table.size() == FaceitWorld.POPULATION + 1)
	var ids := {}
	var names := {}
	for p in world_career["faceit_players"]:
		assert(not ids.has(p["id"]) and not names.has(p["name"]))
		ids[p["id"]] = true
		names[p["name"]] = true
		assert(p["history"].size() == (mini(20,int(p["matches"])) if Special.is_identity(str(p["id"])) else 20),"History must reflect actual played maps: "+str(p["id"]))
	for i in range(1, table.size()):
		assert(int(table[i - 1]["elo"]) >= int(table[i]["elo"]))
	var top := int(table[0]["elo"])
	world_career["elo"] = top + 1
	var wide_count := 0
	for seed_value in range(1, 81):
		var lobby := FaceitWorld.make_lobby(world_career, [], "MIRAGE", seed_value)
		assert(lobby["ours"].size() == 5 and lobby["theirs"].size() == 5)
		var seen := {}
		for p in lobby["ours"] + lobby["theirs"]:
			assert(not seen.has(p["id"]))
			seen[p["id"]] = true
			assert(int(p["rank"]) > 0)
		wide_count += int(bool(lobby["wide"]))
		assert(int(lobby["gain"]) > 0 and int(lobby["loss"]) < 0)
		assert(int(lobby["gain"]) - int(lobby["loss"]) == 50)
	assert(wide_count > 0, "Wide matchmaking should be possible.")
	assert(FaceitWorld.reward(1800, 2000, true) > FaceitWorld.reward(2000, 1800, true))
	var four_stack := ["npc_0000", "npc_0001", "npc_0002"]
	var party := four_stack.slice(0,2)
	for id in party:
		FaceitWorld.profile(world_career,id)["elo"] = 1200
	assert(FaceitWorld.make_lobby(world_career, party, "ANCIENT", 77).is_empty(), "High-Elo player must not boost starter friends.")
	# Return from the elite matchmaking probe to an Elo compatible with the party.
	world_career["elo"] = 1000
	FaceitWorld.profile(world_career,"npc_0002")["elo"]=1200
	assert(FaceitWorld.make_lobby(world_career,four_stack,"ANCIENT",77).is_empty(),"Four-person ranked parties are prohibited")
	var party_lobby := FaceitWorld.make_lobby(world_career, party, "ANCIENT", 77)
	assert(not party_lobby.is_empty(), "Compatible starter party must find a lobby.")
	assert(party_lobby["ours"][1]["id"] == "npc_0000" and party_lobby["ours"][2]["id"] == "npc_0001")
	var faceit_result := simulator.simulate_match(world_career, "ANCIENT", 77, party_lobby)
	assert(int(faceit_result["elo_delta"]) == int(party_lobby["gain"] if faceit_result["won"] else party_lobby["loss"]))
	var before := int(world_career["faceit_players"][0]["matches"])
	FaceitWorld.apply_match(world_career, party_lobby, faceit_result)
	assert(int(world_career["faceit_players"][0]["matches"]) == before + 1)
	assert(world_career["faceit_history"].size() == 1)
	assert(faceit_result["player_stats"].size() == 10)
	for side in ["ours", "theirs"]:
		var kills := 0
		var deaths := 0
		for p in party_lobby[side]:
			var detail: Dictionary = faceit_result["player_stats"][p["id"]]
			kills += int(detail["kills"])
			deaths += int(detail["deaths"])
			assert(int(detail["headshots"]) <= int(detail["kills"]))
		assert(kills == int(faceit_result["our_kills"] if side == "ours" else faceit_result["enemy_kills"]))
		assert(deaths == int(faceit_result["enemy_kills"] if side == "ours" else faceit_result["our_kills"]))
	for p in world_career["faceit_players"]:
		assert(p["history"].size() == (mini(20,int(p["matches"])) if Special.is_identity(str(p["id"])) else 20),"History must reflect actual played maps: "+str(p["id"]))

	var save_manager := SaveManagerScript.new()
	save_manager.save_path = "user://smoke_%d.json" % Time.get_ticks_usec()
	var save_probe: Dictionary = world_career
	save_probe["elo"] = 777
	assert(save_manager.save_career(save_probe), "Career save must succeed.")
	var loaded := save_manager.load_career()
	assert(int(loaded["elo"]) == 777, "Career save must round-trip.")
	assert(loaded["faceit_players"].size() == FaceitWorld.POPULATION and loaded["faceit_history"].size() == 1)
	# Legacy recovery, corrupted primary, old-schema fields and interrupted first save.
	var legacy_bytes:=FileAccess.get_file_as_bytes(save_manager.save_path)
	save_probe["elo"] = 888
	assert(save_manager.save_career(save_probe))
	assert(int(save_manager.load_career()["elo"]) == 888)
	assert(not FileAccess.file_exists(save_manager.save_path+".bak"))
	var old_copy:=FileAccess.open(save_manager.save_path+".bak",FileAccess.WRITE)
	old_copy.store_buffer(legacy_bytes)
	old_copy.close()
	var damaged := FileAccess.open(save_manager.save_path, FileAccess.WRITE)
	assert(damaged != null)
	damaged.store_string("{truncated")
	damaged.close()
	assert(int(save_manager.load_career()["elo"]) == 777)
	save_probe["elo"] = 999
	assert(save_manager.save_career(save_probe))
	assert(int(save_manager.load_career()["elo"]) == 999)
	assert(not FileAccess.file_exists(save_manager.save_path+".bak"))
	var legacy := {"player_name": "legacy", "elo": 912, "day": 7, "future_field": "keep"}
	assert(save_manager.save_career(legacy))
	var migrated := save_manager.load_career()
	assert(int(migrated["elo"]) == 912 and migrated["faceit_players"].is_empty())
	assert(migrated["future_field"] == "keep")
	# Simulate a crash after a staged write but before the primary exists.
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_manager.save_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_manager.save_path + suffix))
	var staged := FileAccess.open(save_manager.save_path + ".tmp", FileAccess.WRITE)
	assert(staged != null)
	staged.store_string(JSON.stringify(legacy))
	staged.close()
	assert(int(save_manager.load_career()["elo"]) == 912)
	assert(save_manager.save_career(legacy))
	assert(int(save_manager.load_career()["elo"]) == 912)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(save_manager.save_path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_manager.save_path + suffix))
	print("PASS: single checkpoint, recovery, legacy migration and interrupted write.")
	save_manager.free()

	print("PASS: 500 match simulations, %d overtimes, %d rounds, tier gates, training impact and save/load validated." % [overtime_count, checked_rounds])
	quit()
