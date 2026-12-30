extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const Names = preload("res://scripts/npc_nicknames.gd")
const Cups = preload("res://scripts/tournaments.gd")
const A = preload("res://scripts/player_attributes.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const Birthdays = preload("res://scripts/real_player_birthdays.gd")
const World = preload("res://scripts/faceit_world.gd")

func _initialize() -> void:
	assert(Streamers.lookup_profile("you").is_empty())
	assert(Streamers.lookup_profile("npc_899999").is_empty())
	assert(Streamers.lookup_profile("npc_900999").is_empty())
	for slot in range(Streamers.BASE_POPULATION, Streamers.LEGACY_TOTAL):
		var id := Streamers.identity(slot)
		var creator := Streamers.lookup_profile(id)
		assert(not creator.is_empty())
		assert(creator == Streamers.DATA[slot - Streamers.BASE_POPULATION])
		assert(A.talent_class(id) == str(creator["talent"]))
	var handles := {}
	for handle in Names.NAMES:
		var key := str(handle).to_lower()
		assert(not handles.has(key))
		handles[key] = true
	assert(handles.size()==1000)
	assert(Names.CATEGORIES[673]=="PRO" and Names.NAMES[673]=="Ax1Le")
	assert(Birthdays.DATES["npc_0673"]=="2002-04-29")
	var counts := {}
	for category in Names.CATEGORIES:
		counts[category] = int(counts.get(category,0))+1
	assert(int(counts["PRO"])==245)
	assert(int(counts.get("VETERAN",0))>=15 and int(counts.get("STREAMER",0))>=10)
	assert(int(counts.get("FACEIT",0))+int(counts.get("CIS",0))+int(counts.get("ANIME",0))+int(counts.get("DEAD_INSIDE",0))+int(counts.get("OLD_SCHOOL",0))>=600)
	assert(Names.TALENT_IDS.size()==20 and Names.PROMISING_IDS.size()==75)
	var teams := {}
	var players := {}
	for division in Data.scene_rosters():
		var count:=17 if division.tier=="T2" else 16
		assert(division["teams"].size()==count)
		var visited := {}
		for edition in range(1,count+1):
			var entries := Cups._entrants(division["teams"],edition)
			assert(entries.size()==3)
			for tag in entries:
				visited[tag]=true
		assert(visited.size()==count)
		for club in division["teams"]:
			assert(not teams.has(club["tag"]))
			teams[club["tag"]]=true
			assert(club["players"].size()==5)
			for handle in club["players"]:
				if handle in ["asap","cobrazera"]:
					var extra:=Streamers.roster_profile("npc_900495" if handle=="asap" else "npc_900496")
					assert(extra.name==handle and extra.category=="PRO" and not handles.has(handle))
				else:
					assert(handles.has(str(handle).to_lower()))
					assert(Names.CATEGORIES[Names.NAMES.find(handle)]=="PRO")
				assert(not players.has(str(handle).to_lower()))
				players[str(handle).to_lower()]=true
	assert(teams.size()==49 and players.size()==245)
	assert(Names.NAMES[30]=="donk" and Names.NAMES[31]=="m0NESY" and Names.NAMES[35]=="ZywOo")
	var donk := {"id":"npc_0030","name":"donk","skill":91.0}
	var dev := A.ensure(donk)
	assert(dev["age"]==19)
	assert(A.age_on_day(dev,56)==20)
	assert(A.age_on_day(dev,55)==19)
	var before := dev["attributes"].duplicate(true) as Dictionary
	dev.erase("birth_reference_v1")
	dev["birth_day"] = -29*365
	donk["career_life"] = {"birth_day":dev["birth_day"]}
	A.ensure(donk)
	assert(dev["age"]==19 and donk["career_life"]["birth_day"]==dev["birth_day"])
	assert(dev["attributes"]==before)
	A.sync_age(donk,366,false)
	assert(dev["age"]==20)
	# A loaded career is dated independently of when the public data was retrieved.
	var loaded := {"day":366,"faceit_players":[donk]}
	dev.erase("birth_reference_v1")
	dev["birth_day"] = -29*365
	donk["career_life"]["birth_day"] = dev["birth_day"]
	World._migrate_reference_ages(loaded)
	assert(dev["age"]==20 and dev["age_day"]==366 and loaded["real_birthdays_v2"])
	var monesy := A.ensure({"id":"npc_0031","name":"m0NESY","skill":90.0})
	assert(monesy["age"]==21)
	var zywoo := A.ensure({"id":"npc_0035","name":"ZywOo","skill":94.0})
	assert(zywoo["age"]==26)
	# The birthday catalog also covers 20 identities in the expanded roster.
	var registered := Birthdays.DATES.duplicate()
	for id in Birthdays.UNKNOWN:
		assert(not registered.has(id))
		registered[id]=null
	for id in Names.REAL_PROFILES: assert(registered.has(id),str(id))
	for slot in range(Streamers.BASE_POPULATION, Streamers.LEGACY_TOTAL):
		assert(registered.has(Streamers.identity(slot)))
	assert(registered.size()==Names.REAL_PROFILES.size()+Streamers.DATA.size()+20)
	for id in Birthdays.DATES:
		var bday := Birthdays.birth_day(str(id),A.EPOCH)
		assert(bday<1)
		var sample := A.ensure({"id":str(id),"skill":60.0})
		if id=="npc_0319":
			assert(sample["birth_day"]==A.Age._scream_prime_birth_day())
		else:
			assert(sample["birth_day"]==bday)
		assert(int(sample["age"])>=13 and int(sample["age"])<=65)

	for i in range(4):
		assert(not players.has(Names.NAMES[i].to_lower()))
	# Audit every authoritative role record without rebuilding 103 full player careers.
	var known_roles_checked := 0
	for id in Names.REAL_PROFILES:
		var reference: Dictionary = Names.REAL_PROFILES[id]
		var slot := int(str(id).trim_prefix("npc_"))
		assert(reference["category"]==Names.CATEGORIES[slot],str(id))
		if not bool(reference.get("role_known",false)): continue
		assert(str(reference.get("role","")) in A.ROLES,"Invalid known role for %s"%str(id))
		known_roles_checked += 1
	assert(known_roles_checked==103)
	for catalog in [A.ElitePotential.DEPTH,A.ElitePotential.PROFILES]:
		for id in catalog:
			assert(Names.REAL_PROFILES[id]["category"]=="PRO",str(id))
			assert(A.talent_class(id)!="ORDINARY",str(id))
	var ids := {"donk":"npc_0030","m0NESY":"npc_0031","Ax1Le":"npc_0673"}
	for nick in ["sh1ro","apEX","b1t","flameZ","mezii"]:
		ids[nick] = "npc_%04d" % Names.NAMES.find(nick)
	for nick in ids:
		var p := {"id":ids[nick],"name":nick,"skill":50.0}
		var model := A.ensure(p)
		assert(model.get("real_profile_v1",false))
		assert(p["preferred_role"]==Names.REAL_PROFILES[ids[nick]]["role"])
		if nick=="Ax1Le":
			assert(float(model["potential"])>=88.0 and int(model["reference_profile_version"])==1)
			assert(A.overall(model)>=80.0)
		for key in A.MECHANICS+A.MENTAL:
			assert(float(model["attributes"][key])<=A.attribute_limit(model,key))
	print("PASS: real database: 1000 mixed unique handles, 49 clubs, 245 unique core players, cup rotation")
	quit()
