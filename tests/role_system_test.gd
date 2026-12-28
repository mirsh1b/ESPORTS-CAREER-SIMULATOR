extends SceneTree
const Roles = preload("res://scripts/role_system.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Sim = preload("res://scripts/match_simulator.gd")
const Negotiation = preload("res://scripts/role_negotiation.gd")
const Fairness = preload("res://tests/role_fairness_audit.gd")

func _initialize() -> void:
	_role_seed_regression()
	_legacy_audit_regression()
	_reference_role_migration_regression()
	var c := Data.fresh_career()
	assert(Roles.Choice.needs_choice(c))
	assert(not Roles.Choice.choose(c,"INVALID"))
	assert(Roles.Choice.choose(c,"AWP"))
	var initial := Roles.player_data(c)
	assert(Roles.skill(initial,"AWP")>Roles.skill(initial,"ENTRY"))
	var skills: Dictionary = c["role_skills"].duplicate(true)
	var counts: Dictionary = c["role_matches"].duplicate(true)
	assert(Roles.Choice.choose(c,"IGL"))
	Roles.player_data(c)
	assert(c["role_skills"]==skills and c["role_matches"]==counts)
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	assert(not Roles.Choice.needs_choice(restored) and restored["preferred_role"]=="IGL")
	restored.erase("role_choice_confirmed")
	assert(Roles.Choice.needs_choice(restored))
	World.ensure_world(c)
	for p in c["faceit_players"]:
		assert(p["role_skills"].size()==5)
	var lobby := World.make_lobby(c, [], "MIRAGE", 42)
	Roles.prepare(lobby,"AWP",true,"WINDOW","MIRAGE")
	var locked_role := str(lobby["role_plan_ours"]["roles"]["you"])
	assert(locked_role in Roles.ROLES)
	assert(lobby["role_plan_ours"]["ct"]["you"] in Roles.positions("MIRAGE"))
	for side in ["ours","theirs"]:
		var plan: Dictionary = lobby["role_plan_"+side]
		var unique_roles := {}
		var unique_positions := {}
		for p in lobby[side]:
			unique_roles[p["role"]]=true
			unique_positions[p["ct_position"]]=true
		assert(unique_roles.size()==5 and unique_positions.size()==5)
		assert(plan["roles"].size()==5)
	var strong := lobby.duplicate(true)
	var weak := lobby.duplicate(true)
	for p in strong["ours"]:
		p["role_skills"][p["role"]]=100.0
		p["role_skill"]=100.0
	for p in weak["ours"]:
		p["role_skills"][p["role"]]=1.0
		p["role_skill"]=1.0
	assert(Roles.team_power(strong["ours"],strong["role_plan_ours"],true)>Roles.team_power(weak["ours"],weak["role_plan_ours"],true))
	var better := 0
	var worse := 0
	var sim := Sim.new()
	for seed_value in range(1,151):
		better += int(sim.simulate_match(c,"MIRAGE",seed_value,strong)["won"])
		worse += int(sim.simulate_match(c,"MIRAGE",seed_value,weak)["won"])
	assert(better>worse,"Role mastery must improve round results.")
	var result := sim.simulate_match(c,"MIRAGE",77,lobby)
	assert(result["scoreboard"][0]["role"]==locked_role)
	var profile := Roles.player_data(c)
	var previous := Roles.skill(profile,"AWP")
	Roles.experience(profile,"AWP",0.5)
	assert(Roles.skill(Roles.player_data(c),"AWP")>previous)
	assert(int(c["role_matches"]["AWP"])==1)
	var team: Array = lobby["ours"]
	var plan: Dictionary = lobby["role_plan_ours"]
	var preferred := {}
	for p in team:
		preferred[p["id"]] = Roles.preferred_ct("MIRAGE", str(plan["roles"][p["id"]]))
	var signatures := {}
	var effects := {}
	# Each seat takes three bits. Skip the human seat so all four NPCs
	# vary independently, regardless of the controller's lineup position.
	var actor_slot := team.find_custom(func(member): return member["id"]=="you")
	assert(actor_slot>=0)
	var mask := (1 << (3*actor_slot))-1
	for seed_value in range(4096):
		var npc_seed := (seed_value & mask) | ((seed_value & ~mask) << 3)
		var outcome := Negotiation.evaluate(team, plan["roles"], plan["ct"], preferred, {"seed": npc_seed, "style": "BALANCED"})
		signatures[outcome["signature"]] = true
		var vector := PackedStringArray()
		for p in team:
			if p["id"] != "you":
				var reaction: Dictionary = outcome["reactions"][p["id"]]
				vector.append("%.3f/%.3f/%d" % [reaction["stress"], reaction["commitment"], reaction["relationship_delta"]])
		effects[";".join(vector)] = true
	assert(signatures.size() == 4096 and effects.size() > 2000, "Response vectors must have distinct mechanical consequences.")
	var calm := Roles.assign(team, "AWP", true, "WINDOW", "MIRAGE", {"seed": 4095, "style": "TEAM FIRST"})
	var firm := Roles.assign(team, "AWP", true, "WINDOW", "MIRAGE", {"seed": 4095, "style": "FIRM"})
	assert(calm["roles"] == firm["roles"] and calm["ct"]==firm["ct"],"Conversational style cannot seize a role")
	assert(float(calm["friction"]) < float(firm["friction"]))
	var replay := Roles.assign(team, "AWP", true, "WINDOW", "MIRAGE", {"seed": 4095, "style": "TEAM FIRST"})
	assert(calm == replay, "Rebuilding the screen must not reroll the negotiation.")
	# Deliberate AWP collision: one human and two NPC specialists.
	var contested_team: Array = team.duplicate(true)
	for index in range(contested_team.size()):
		var member: Dictionary = contested_team[index]
		if index<3:
			member["preferred_role"] = "AWP"
			member["role_skills"]["AWP"] = 100.0 if member["id"]=="you" else 55.0
			for alternative in ["ENTRY","SUPPORT","RIFLER","IGL"]:
				member["role_skills"][alternative] = 45.0
	var dispute_plan := Roles.assign(contested_team,"AWP",true,"WINDOW","MIRAGE",{"seed":4095,"style":"FIRM"})
	assert(dispute_plan["roles"]["you"]=="AWP")
	assert(not dispute_plan["disputes"].is_empty())
	var angry := 0
	var baseline := 0
	var calm_angry := 0
	var disputed := 0
	var fixed_positions: Dictionary = dispute_plan["ct"]
	var expected_positions := {}
	for member in contested_team:
		expected_positions[member["id"]] = Roles.preferred_ct("MIRAGE",str(dispute_plan["roles"][member["id"]]))
	for seed_value in range(512):
		var harsh := Negotiation.evaluate(contested_team,dispute_plan["roles"],fixed_positions,expected_positions,{"seed":seed_value,"style":"FIRM","requested_role":"AWP","insist":true})
		var gentle := Negotiation.evaluate(contested_team,dispute_plan["roles"],fixed_positions,expected_positions,{"seed":seed_value,"style":"TEAM FIRST","requested_role":"AWP","insist":false})
		var npc_slot := 0
		for member in contested_team:
			var id := str(member["id"])
			if id=="you":
				npc_slot+=1
				continue
			var reaction: Dictionary = harsh["reactions"][id]
			if reaction["contested"]:
				disputed += 1
				angry += int(reaction["state"] in ["ARGUES","WITHDRAWS"])
				baseline += int(Negotiation.disposition(seed_value,npc_slot)>=6)
				calm_angry += int(gentle["reactions"][id]["state"] in ["ARGUES","WITHDRAWS"])
			npc_slot += 1
	assert(disputed>0 and angry>baseline and angry>calm_angry)
	assert(Roles.assign(contested_team,"AWP",true,"WINDOW","MIRAGE",{"seed":4095,"style":"FIRM"})==dispute_plan)
	print("PASS: contested role escalation: %d/%d strong disputes vs %d baseline and %d conciliatory" % [angry,disputed,baseline,calm_angry])
	print("PASS: %d response vectors; %d mechanical vectors; role coverage and impact. Wins %d vs %d." % [signatures.size(), effects.size(), better,worse])
	Fairness.run(c)
	quit()

func _role_seed_regression() -> void:
	for i in range(100):
		var p := {"id":"npc_seed_%d"%i,"skill":75.0,"preferred_role":Roles.ROLES[i%5]}
		Roles.init_profile(p)
		for role in Roles.ROLES:
			if role!=p["preferred_role"]: assert(Roles.skill(p,p["preferred_role"])>Roles.skill(p,role))
		var rng := RandomNumberGenerator.new()
		rng.seed=absi(str(p["id"]).hash())+9137
		var legacy := Roles._seed_role(p["id"],rng)
		if legacy==p["preferred_role"]: continue
		var old := {"id":p["id"],"skill":90.0,"preferred_role":p["preferred_role"],"development":{"signature_initialized_v3":true,"age_day":19,"training_units":10.0,"talent_class":"PRODIGY","potential":98.0},"role_skills":{},"role_matches":{legacy:12},"history":[{"kills":20,"deaths":10}]}
		for role in Roles.ROLES: old["role_skills"][role]=80.0
		old["role_skills"][legacy]=98.0
		old["role_skills"][old["preferred_role"]]=97.0
		var veteran := old.duplicate(true)
		veteran["development"]["age_day"]=1000
		assert(not Roles.repair_early_signature(veteran) and float(veteran["role_skills"][legacy])==98.0)
		var history: Array=old["history"].duplicate(true)
		assert(Roles.repair_early_signature(old))
		assert(float(old["role_skills"][legacy])<90.0 and float(old["role_skills"][old["preferred_role"]])==97.0)
		assert(old["history"]==history and int(old["role_matches"][legacy])==12 and float(old["skill"])==90.0)
		var restored: Dictionary=JSON.parse_string(JSON.stringify(old))
		assert(not Roles.repair_early_signature(restored))
	print("PASS: known-role initialization and bounded legacy signature migration")

func _reference_role_migration_regression() -> void:
	var monesy := {"id":"npc_0031","name":"m0NESY","skill":87.0}
	var monesy_data := Attributes.ensure(monesy)
	Roles.init_profile(monesy)
	var monesy_ovr := Attributes.overall(monesy_data)
	monesy["preferred_role"] = "SUPPORT"
	monesy["role_skills"]["SUPPORT"] = minf(99.0,monesy_ovr+9.0)
	monesy["role_skills"]["AWP"] = maxf(1.0,monesy_ovr-7.0)
	var ax1le := {"id":"npc_0673","name":"Ax1Le","skill":56.0,"npc_category":"COMPETITIVE"}
	var ax1le_data := Attributes.ensure(ax1le)
	for key in Attributes.MECHANICS+Attributes.MENTAL:
		ax1le_data["attributes"][key] = 56.0
		ax1le_data["attribute_caps"][key] = 70.0
	for map_name in Attributes.MAPS:
		ax1le_data["maps"][map_name] = 56.0
	ax1le_data["potential"] = 70.0
	ax1le_data.erase("reference_profile_version")
	ax1le_data["real_profile_v1"] = true
	ax1le_data["talent_version"] = Attributes.TALENT_VERSION
	ax1le["skill"] = 56.0
	ax1le["preferred_role"] = "IGL"
	Roles.init_profile(ax1le)
	var career := {"faceit_players":[monesy,ax1le],"reference_roles_v3":true}
	World._repair_initial_roles(career)
	assert(monesy["preferred_role"]=="AWP")
	assert(ax1le["preferred_role"]=="RIFLER")
	assert(ax1le["npc_category"]=="PRO")
	assert(Attributes.overall(ax1le_data)>=80.0 and float(ax1le_data["potential"])>=88.0)
	assert(int(ax1le_data["reference_profile_version"])==1)
	assert(int(career["reference_profiles_v1_upgraded"])==1)
	var once := career.duplicate(true)
	World._repair_initial_roles(career)
	assert(career==once,"Reference role/profile migration must be idempotent.")
	print("PASS: known-role sync restores m0NESY AWP and upgrades Ax1Le without resetting progress")

func _legacy_audit_regression() -> void:
	var players: Array = []
	for i in range(1000):
		var p := {"id":"npc_audit_%d"%i,"skill":50.0,"preferred_role":Roles.ROLES[i%5],"role_matches":{"ENTRY":7},"history":[{"kills":20,"deaths":10}],"elo":1500}
		Roles.init_profile(p)
		players.append(p)
	var before := players.duplicate(true)
	var invalid: Dictionary={"id":"npc_invalid","skill":50.0,"preferred_role":"ENTRY","role_skills":{"ENTRY":65.0,"AWP":-10.0,"IGL":null},"role_matches":{"ENTRY":9,"AWP":-1},"history":[{"kills":22,"deaths":12}],"elo":1800}
	players.append(invalid)
	var c := {"faceit_players":players,"reference_roles_v2":true}
	World._repair_initial_roles(c)
	assert(c["reference_roles_v3_checked"]==1001 and c["reference_roles_v3_repaired"]==1)
	assert(players.slice(0,1000)==before)
	assert(invalid["role_skills"]["ENTRY"]==65.0 and invalid["role_matches"]["ENTRY"]==9 and invalid["role_matches"]["AWP"]==0)
	assert(invalid["history"]==[{"kills":22,"deaths":12}] and invalid["elo"]==1800)
	var once := c.duplicate(true)
	World._repair_initial_roles(c)
	assert(c==once)
	var restored: Dictionary=JSON.parse_string(JSON.stringify(c))
	assert(not Roles.audit_legacy_profile(restored["faceit_players"][-1]))
	# Reuse exact recovery order and never overwrite a protected original.
	var manager = load("res://scripts/save_manager.gd").new()
	var path := "user://role_migration_regression_%d.json"%Time.get_ticks_usec()
	var original := '{"player_name":"Migration test","elo":1500}'
	var f := FileAccess.open(path+".bak",FileAccess.WRITE)
	f.store_string(original)
	f.close()
	assert(int(manager._read_recoverable(path)["elo"])==1500)
	assert(FileAccess.get_file_as_string(path+".bak")==original and not FileAccess.file_exists(path+".pre_roles_v3.bak"))
	f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string('{"player_name":"Migration test","elo":1600}')
	f.close()
	assert(int(manager._read_recoverable(path)["elo"])==1600)
	manager._cleanup_slot_backups(path)
	assert(not FileAccess.file_exists(path+".bak") and not FileAccess.file_exists(path+".pre_roles_v3.bak"))
	for suffix in ["",".bak",".pre_roles_v3.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	manager.free()
	print("PASS: 1001 NPCs audited; valid profiles, history and original recovery bytes preserved")
