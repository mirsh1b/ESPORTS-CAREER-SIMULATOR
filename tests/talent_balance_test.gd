extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const A = preload("res://scripts/player_attributes.gd")
const R = preload("res://scripts/role_system.gd")
const W = preload("res://scripts/faceit_world.gd")
const Special = preload("res://scripts/special_npc.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	W.ensure_world(c)
	var counts := {"ORDINARY":0,"PROMISING":0,"TALENT":0,"PRODIGY":0}
	var high := 0
	var sum_ovr := 0.0
	for p in c["faceit_players"]:
		var d := A.ensure(p)
		if int(p.get("population_slot",0))<W.BASE_POPULATION:
			counts[d["talent_class"]] += 1
		assert(float(d["potential"]) + 0.1 >= A.overall(d))
		high += int(A.overall(d) >= 90.0)
		sum_ovr += A.overall(d)
	# Five signature rookies, plus s1mple and the authored ScreaM profile.
	assert(counts == {"ORDINARY":898,"PROMISING":75,"TALENT":21,"PRODIGY":6})
	var visible := {"TALENT":0,"WORKER":0}
	var normal_count := 0
	var setback_count := 0
	var focused_count := 0
	for p in c["faceit_players"]:
		if int(p.get("population_slot",0))>=W.BASE_POPULATION:
			continue
		var kind := A.prospect_kind(p)
		if kind.is_empty():
			assert(A.prospect_growth(p,365)==1.0)
			assert(A.prospect_training_bonus(p,365)==0)
			continue
		visible[kind] += 1
		var restored: Dictionary = JSON.parse_string(JSON.stringify(p))
		assert(A.prospect_kind(restored)==kind)
		for day in range(1,1441,7):
			var phase := A.prospect_phase(p,day)
			assert(phase==A.prospect_phase(restored,day))
			match phase:
				"SETBACK":
					setback_count += 1
					assert(A.prospect_growth(p,day)<1.0 and A.prospect_training_bonus(p,day)<0)
				"FOCUSED":
					focused_count += 1
					assert(A.prospect_growth(p,day)>1.0)
					assert(A.prospect_training_bonus(p,day)>0)
				_:
					normal_count += 1
		var sample: Dictionary = p.duplicate(true)
		var tested := false
		for day in range(1,1441):
			if A.prospect_phase(sample,day)=="SETBACK":
				var before := float(sample["development"]["attributes"]["aim"])
				A.prospect_daily_decay(sample,day)
				assert(float(sample["development"]["attributes"]["aim"])<before)
				tested = true
				break
		if not tested:
			assert(A.prospect_growth(sample,1440)>1.0)
	assert(visible=={"TALENT":27,"WORKER":25})
	assert(setback_count>0 and focused_count>0 and normal_count>0)
	assert(A.prospect_label("TALENT","ru")=="Талант")
	assert(A.prospect_label("WORKER","ru")=="Потенциальный талант")
	assert(A.prospect_kind({"id":"you","development":{"talent_class":"PRODIGY"}}).is_empty())
	print("PROSPECTS: ",visible,"; sampled normal=",normal_count," focused=",focused_count," setback=",setback_count)
	var fixture := {"id":"npc_0997","development":{"talent_class":"PROMISING"}}
	assert(A.prospect_kind(fixture)=="WORKER")
	assert(A.match_prospect({"ours":[fixture],"theirs":[]},"npc_0997")=="WORKER")
	assert(A.match_prospect({"ours":[fixture],"theirs":[]},"unknown").is_empty())
	assert(high <= 25)
	var legacy := {"id":"npc_0000","skill":91.0}
	var d := A.ensure(legacy)
	d.erase("talent_version")
	d["potential"] = 100.0
	assert(A.overall(A.ensure(legacy)) < 89.0)
	assert(float(d["potential"]) <= 82.0)
	var ordinary := {"id":"npc_0000","skill":50.0}
	A.ensure(ordinary)
	R.init_profile(ordinary)
	for i in range(5000):
		R.train(ordinary, str(ordinary["preferred_role"]), 0.1)
	assert(R.skill(ordinary,str(ordinary["preferred_role"])) <= 72.01)
	var start := A.overall(ordinary["development"])
	for day in range(2, 366 * 5):
		A.sync_age(ordinary, day)
		A.train_npc(ordinary,"RIFLER",0.15)
	assert(A.overall(ordinary["development"]) >= start - 8.0)
	assert(A.overall(ordinary["development"]) <= 84.01)
	# Stress migration with deliberately inflated legacy NPCs, then check every skill.
	var perfect_slots := 0
	var exceptional := 0
	var named_specialists := 0
	var special_count := 0
	for p in c["faceit_players"]:
		var profile: Dictionary = p["development"]
		profile["talent_version"] = 1
		for key in A.MECHANICS+A.MENTAL:
			profile["attributes"][key] = 100.0
		for map_name in A.MAPS:
			profile["maps"][map_name] = 100.0
		for role in R.ROLES:
			p["role_skills"][role] = 100.0
	c["talent_balance_v4"] = false
	W.ensure_world(c)
	for p in c["faceit_players"]:
		var profile := A.ensure(p)
		var has_exceptional := false
		var is_special := Special.is_identity(str(p["id"]))
		var standard_npc := int(p.get("population_slot",-1))>=0 and int(p.get("population_slot",-1))<W.BASE_POPULATION
		special_count += int(is_special)
		# EvilArthas caps follow the authored career arc; they are not static
		# Special.CAPS once the player has moved away from the starting phase.
		var special_caps: Array = Special.arc_attributes(int(profile.get("arthas_arc_elapsed",0))) if is_special else []
		for key in A.MECHANICS+A.MENTAL:
			var value := float(profile["attributes"][key])
			assert(value<=A.attribute_limit(profile,key))
			if is_special:
				var special_index: int=(A.MECHANICS+A.MENTAL).find(key)
				assert(special_caps.size()==10 and is_equal_approx(A.attribute_limit(profile,key),float(special_caps[special_index])))
			else:
				if standard_npc: perfect_slots += int(value>=99.5)
			has_exceptional = has_exceptional or value>=95.0
		# Jerry is an explicitly authored captain with a single 96 cap, not
		# a generated talent. Keep the standard quota and verify his exact caps.
		if str(p["id"])=="npc_900143":
			assert(str(p["name"])=="Jerry" and profile["talent_class"]=="ORDINARY")
			var expected_caps := [76,73,78,73,80,93,89,91,96,83]
			for index in range(expected_caps.size()):
				assert(is_equal_approx(A.attribute_limit(profile,(A.MECHANICS+A.MENTAL)[index]),float(expected_caps[index])))
			assert(has_exceptional)
			named_specialists+=1
		else:
			exceptional += int(has_exceptional and not is_special and standard_npc)
		for role in R.ROLES:
			assert(float(p["role_skills"][role])<=A.role_limit(profile,role==p["preferred_role"]))
		for map_name in A.MAPS:
			assert(float(profile["maps"][map_name])<=A.map_limit(profile))
	assert(special_count==1, "Expected exactly one EvilArthas exception")
	assert(named_specialists==1,"Expected one authored captain specialization")
	assert(perfect_slots==5 and exceptional<=25, "Standard NPC balance: perfect=%d exceptional=%d"%[perfect_slots,exceptional])
	var unique_names := {}
	var signatures := {}
	for p in c["faceit_players"]:
		var nick := str(p["name"]).to_lower()
		assert(not unique_names.has(nick))
		unique_names[nick] = true
		var profile: Dictionary = p["development"]
		if profile["talent_class"]=="PRODIGY":
			assert(profile.has("signature_style"))
			signatures[profile["signature_style"]] = true
	assert(unique_names.size()==W.POPULATION and signatures.size()==7)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(c))
	W.ensure_world(saved)
	for i in range(W.POPULATION):
		assert(saved["faceit_players"][i]["development"]["talent_class"] == c["faceit_players"][i]["development"]["talent_class"])
	print("PASS: talent quotas ", counts, "; initial 90+ OVR ", high, "; mean OVR ", sum_ovr / float(W.POPULATION), "; migration and specialization bounds.")
	quit()
