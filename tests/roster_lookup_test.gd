extends SceneTree
const Lookup=preload("res://scripts/roster_lookup.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const World=preload("res://scripts/faceit_world.gd")
const Profile=preload("res://scripts/player_profile.gd")
const Data=preload("res://scripts/game_data.gd")
const Calendar=preload("res://scripts/career_calendar.gd")

func old_find(entries: Array,id: String,nickname: String="") -> Dictionary:
	var ladder := entries.duplicate()
	ladder.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a["elo"]) > int(b["elo"]) if int(a["elo"]) != int(b["elo"]) else str(a["id"]) < str(b["id"]))
	for i in range(ladder.size()):
		var p: Dictionary=ladder[i]
		if str(p["id"])==id: return {"player":p,"rank":i+1,"population":ladder.size()}
	if not nickname.is_empty():
		for i in range(ladder.size()):
			var p: Dictionary=ladder[i]
			if p["id"]!="you" and str(p["name"])==nickname: return {"player":p,"rank":i+1,"population":ladder.size()}
	return {}

func _initialize() -> void:
	var players: Array=[]
	for i in range(1130):
		players.append({"id":"npc_%04d"%i if i<1000 else "npc_%d"%(900000+i-1000),"name":"player%d"%i,"elo":650+posmod(i*1297,3700)})
	var entries:=players.duplicate()
	entries.append({"id":"you","name":"player15","elo":2000})
	for i in range(24): entries.append({"id":"npc_alt_%04d_1"%i,"name":"alt%d"%i,"elo":1800+i})
	for i in range(0,1130,7):
		assert(Lookup.find(entries,players[i]["id"],"player0")==old_find(entries,players[i]["id"],"player0"))
		assert(Lookup.find(entries,"club-id",players[i]["name"])==old_find(entries,"club-id",players[i]["name"]))
	assert(Lookup.find(entries,"missing","missing").is_empty())
	assert(Lookup.find(entries,"you","player1")==old_find(entries,"you","player1"))
	var tie:= [{"id":"b","name":"same","elo":1000},{"id":"a","name":"same","elo":1000},{"id":"you","name":"same","elo":2000}]
	assert(Lookup.find(tie,"missing","same")==old_find(tie,"missing","same"))
	for i in range(1130): assert(Lookup.active(players,players[i]["id"])==players[i])
	var shuffled:=players.duplicate()
	shuffled.reverse()
	for i in [0,999,1000,1129]: assert(Lookup.active(shuffled,players[i]["id"])==players[i])
	var replaced:=players.duplicate()
	replaced[1000]={"id":"npc_5000","name":"new","elo":700}
	assert(Lookup.active(replaced,"npc_900000").is_empty())
	assert(Lookup.active(replaced,"npc_5000")==replaced[1000])
	var fixture := {"faceit_players":replaced,"npc_generations":{"retired":{"npc_900000":players[1000]}}}
	assert(Accounts.owner(fixture,"npc_900000")==players[1000])
	assert(World.profile(fixture,"npc_900000")==players[1000])
	assert(Accounts.owner(fixture,"npc_alt_5000_1")==replaced[1000])
	assert(World.profile(fixture,"npc_5000")==replaced[1000])
	var dispatch:=Calendar.DispatchIndex.new()
	var live: Array=[{"id":"npc_5000"},{"id":"npc_coach_test"}]
	var clock:={"faceit_players":live,"npc_generations":{"newcomers":1},"population_schema_v4":true,"catalog_media_removed_v2":true,"_calendar_checkpoint_inflight":true,"day":223}
	assert(dispatch.prepare(clock))
	assert(dispatch.roster_slot(live,"npc_coach_test")==1)
	assert(dispatch.roster_slot(live.duplicate(),"npc_coach_test")==-1)
	assert(is_same(Accounts.owner(clock,"npc_coach_test"),live[1]))
	live[1]={"id":"npc_coach_test","elo":2010}
	assert(is_same(Accounts.owner(clock,"npc_coach_test"),live[1]))
	live.reverse()
	assert(is_same(Accounts.owner(clock,"npc_coach_test"),live[0]))
	assert(is_same(Accounts.owner(clock,"npc_alt_5000_1"),live[1]))
	live[0]={"id":"npc_5000"}
	clock.npc_generations.newcomers+=1
	assert(not dispatch.prepare(clock))
	assert(is_same(Lookup.active(live,"npc_5000"),live[0]))
	assert(Lookup.active(live,"npc_coach_test").is_empty())
	var career := Data.fresh_career()
	career["faceit_players"]=players
	var ladder := World.account_ladder(career)
	var target: Dictionary = players[1070]
	assert(Profile.resolve_id(career,"club-id",str(target["name"]))==target["id"])
	assert(Profile.find(career,"club-id",str(target["name"]))==old_find(ladder,"club-id",str(target["name"])))
	var started:=Time.get_ticks_usec()
	for i in range(200): old_find(entries,"club-id","player%d"%(i*5))
	var old_us:=Time.get_ticks_usec()-started
	started=Time.get_ticks_usec()
	for i in range(200): Lookup.find(entries,"club-id","player%d"%(i*5),false)
	print("BENCH lookup old_us=",old_us," new_us=",Time.get_ticks_usec()-started)
	print("PASS: exact profile selection and rank, tie ordering, shuffled and replacement slots")
	quit()
