extends SceneTree
const Allocation = preload("res://scripts/role_allocation.gd")
const Negotiation = preload("res://scripts/role_negotiation.gd")
const Roles = preload("res://scripts/role_system.gd")

func _initialize() -> void:
	_verify_concurrent_club_tier_cache()
	var options: Array = []
	_permute([],Allocation.ROLES,options)
	assert(options.size()==120)
	var rng := RandomNumberGenerator.new()
	rng.seed=1234567
	for fixture in range(48):
		var team: Array = []
		for i in range(5):
			var skills := {}
			for role in Allocation.ROLES:
				skills[role]=50.0 if fixture%4==0 else rng.randf_range(15.0,95.0)
			var p := {"id":"p%d"%i,"name":"p%d"%i,"skill":50.0,"role_skills":skills,"preferred_role":Allocation.ROLES[rng.randi_range(0,4)],"respect":float(fixture%7)*10.0}
			team.append(p)
		var wanted := Allocation.requests(team)
		for ranked in [false,true]:
			var expected := _reference_assign(team,wanted,options,fixture,ranked)
			var actual := Allocation.assign_roles(team,wanted,options,fixture,ranked)
			assert(actual==expected,"Assignment changed for fixture %d"%fixture)
	print("ROLE PROGRESS: 96 ranked and legacy assignments compared")
	var sparse := [{"id":"you","name":"Human","role_skills":{"AWP":60.0,"ENTRY":55.0}},{"id":"npc","name":"NPC","preferred_role":"AWP","skill":75.0}]
	var roles := {"you":"AWP","npc":"ENTRY"}
	var positions := {"you":"WINDOW","npc":"A SITE"}
	var context := {"seed":3,"style":"BALANCED","requested_role":"AWP"}
	var result := Negotiation.evaluate(sparse,roles,positions,positions,context)
	sparse[0]["skill"]=34.0
	assert(result==Negotiation.evaluate(sparse,roles,positions,positions,context),"Missing skill must use the same neutral legacy fallback")
	assert(result["reactions"].size()==2)
	print("PASS: 96 exact role allocations and sparse-profile negotiation parity")
	quit()

func _permute(prefix: Array, remaining: Array, out: Array) -> void:
	if remaining.is_empty():
		out.append(prefix)
		return
	for i in range(remaining.size()):
		var rest := remaining.duplicate()
		var value = rest.pop_at(i)
		_permute(prefix+[value],rest,out)

# Frozen pre-optimization reference; keep this independent of the cache.
func _reference_assign(team: Array, wanted: Dictionary, permutations: Array, seed_value: int, ranked: bool = true) -> Dictionary:
	var claimants := Allocation.claims(wanted)
	var highest := {}
	for p in team:
		var role: String = wanted[str(p["id"])]
		highest[role]=maxf(float(highest.get(role,-INF)),Allocation.role_score(p,role,ranked))
	var scores: Array[Dictionary] = []
	for p in team:
		var id := str(p["id"])
		var by_role := {}
		for role in Allocation.ROLES:
			var value := Allocation.role_score(p,role,ranked)
			# Every claimed role belongs to one of its claimants. Only vacant roles are filled.
			if role!=wanted[id] and claimants.has(role):
				by_role[role]=-INF
				continue
			if role==wanted[id]:
				if ranked:
					var mastery := Allocation.role_score(p,role,false)
					# Compare directly against every other request without a cache.
					var outmatched := false
					for rival in team:
						if wanted[rival.id]==role and rival.role_skills[role]>=mastery+5.0:
							outmatched=true
					if outmatched:
						by_role[role]=-INF
						continue
					var others := 0.0
					for alt in Allocation.ROLES:
						if alt!=role: others+=Allocation.role_score(p,alt,false)/4.0
					value+=13.0+maxf(0.0,value-50.0)*0.65+clampf((mastery-others)*0.15,0.0,5.0)
					value+=2.5*(Allocation.role_score(p,role)-float(highest[role]))
				else:
					value+=11.0
				value+=clampf(float(p.get("respect",0.0))*0.05,0.0,5.0)
				if claimants[role].size()>1:
					value+=1.0+minf(3.0,log(1.0+maxf(0.0,float(p.get("role_matches",{}).get(role,0))))*0.7)
			by_role[role]=value
		scores.append(by_role)
	var selected := Allocation._pick(scores,permutations,seed_value)
	var out := {}
	for i in range(5): out[str(team[i]["id"])]=selected[i]
	return out



func _verify_concurrent_club_tier_cache() -> void:
	var failures: Array[String] = []
	var failures_mutex := Mutex.new()
	var threads: Array[Thread] = []
	for worker_index in range(8):
		var worker_id := worker_index
		var thread := Thread.new()
		var start_error := thread.start(func() -> void:
			for _iteration in range(128):
				var profile: Dictionary = {"id":"role_cache_%d" % worker_id,"career_life":{"club":"POL"}}
				var tier := Allocation._contract_tier(profile)
				if tier != "T3":
					failures_mutex.lock()
					failures.append("worker %d returned %s" % [worker_id,tier])
					failures_mutex.unlock()
		)
		assert(start_error == OK)
		threads.append(thread)
	for thread in threads:
		thread.wait_to_finish()
	assert(failures.is_empty(),"Concurrent club-tier cache initialization failed: "+str(failures))
	Roles.warm_cache()
	assert(Allocation._contract_tier({"id":"role_cache_main","career_life":{"club":"POL"}}) == "T3")
	print("PASS: concurrent club-tier cache initialization and role warm-up")
