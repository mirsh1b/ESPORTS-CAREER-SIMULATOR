extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")
const Clock = preload("res://scripts/career_calendar.gd")
const Parties = preload("res://scripts/npc_parties.gd")
const Live = preload("res://scripts/live_faceit.gd")
const Mod = preload("res://scripts/faceit_moderation.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const Queue = preload("res://scripts/shared_faceit_queue.gd")
const LFG = preload("res://scripts/underground_lfg.gd")

func check_lobby(lobby: Dictionary) -> int:
	assert(lobby.get("ours",[]).size()==5 and lobby.get("theirs",[]).size()==5)
	var ours := Parties.ids(lobby["ours"])
	var theirs := Parties.ids(lobby["theirs"])
	var seen := {}
	for group in lobby.get("party_groups",[]):
		assert(group.size() in [2,3,5])
		var side: Array = ours if group[0] in ours else theirs
		for id in group:
			assert(id in side and not seen.has(id))
			seen[id]=true
			assert(Parties.number(lobby,id)>0)
	return lobby.get("party_groups",[]).size()

func _initialize() -> void:
	# A and C are both friends with B, but explicitly dislike each other.
	# Also reject a third member outside the allowed party Elo spread.
	var conflict_pool := [
		{"id":"npc_a","elo":1500,"faceit_social":{"friends":["npc_b"],"blocked":["npc_c"]},"career_life":{"relations":{"npc_b":4,"npc_c":-3}}},
		{"id":"npc_b","elo":2100,"faceit_social":{"friends":["npc_a","npc_c"]},"career_life":{"relations":{"npc_a":4,"npc_c":4}}},
		{"id":"npc_c","elo":2700,"faceit_social":{"friends":["npc_b"],"blocked":["npc_a"]},"career_life":{"relations":{"npc_a":-3,"npc_b":4}}}
	]
	var replay:={"status":"CONTACT","last_day":5,"games":1,"wins":1,"trust":44,"tension":0}
	var chosen:=0
	for i in 100:
		var candidate:="npc_%d"%i
		var ok:=Parties.rematch_pair(replay,6,3,"npc_a",candidate)
		assert(ok==Parties.rematch_pair(replay,6,3,candidate,"npc_a"))
		assert(not Parties.rematch_pair(replay,8,3,"npc_a",candidate))
		chosen+=int(ok)
	assert(chosen>0 and chosen<100)
	var formed := 0
	for day in range(1,101):
		for group in Parties.form(conflict_pool,day,1080):
			formed+=1
			assert(group.size()==2,"Conflicting players formed a trio")
			assert(Parties.compatible(group[0],group[1]))
	assert(formed>0)
	var c := Data.fresh_career()
	World.ensure_world(c)
	Clock.state(c)["minute"] = 1080
	c["elo"] = 2000
	var eligible: Array = []
	for p in c["faceit_players"]:
		if Rules.available(c,str(p["id"]),1,1080) and not Mod.banned(c,str(p["id"]),1) and not World.potential_account_buyer(p):
			p["elo"] = 2000
			eligible.append(p)
	assert(eligible.size()>30)
	for i in range(0,eligible.size()-1,2):
		var a: Dictionary = eligible[i]
		var b: Dictionary = eligible[i+1]
		Parties.RankedContacts._store(Parties.RankedContacts.ensure(c),Parties.RankedContacts.uid(a),Parties.RankedContacts.uid(b),
			{"status":"FRIEND","trust":75,"games":7,"last_day":1,"wins":5,"cooldown":0,"tension":0},1)
		a["career_life"]["relations"] = {b["id"]:4}
		b["career_life"]["relations"] = {a["id"]:4}
	var marked := 0
	for seed_value in range(30):
		var lobby := World.make_lobby(c,[],"MIRAGE",seed_value,100)
		if check_lobby(lobby)>0:
			marked+=1
			assert(check_lobby(JSON.parse_string(JSON.stringify(lobby)))>0)
	assert(marked>=15)
	var s := Rules.social(c)
	var members := Parties.ids(eligible.slice(0,4))
	s["friends"] = members.duplicate()
	for id in members:
		var bond := Dialogue.bond(s,id)
		bond["trust"]=100
		bond["tension"]=0
	assert(Rules.queue_party_reason(c,members.slice(0,3))=="PARTY TOO LARGE")
	assert(World.make_lobby(c,members.slice(0,3),"MIRAGE",42,100).is_empty())
	assert(World.make_lobby(c,members,"MIRAGE",42,100).is_empty())
	assert(Rules.queue_party_reason(c,members.slice(0,2)).is_empty())
	assert(check_lobby(World.make_lobby(c,members.slice(0,2),"MIRAGE",42,100))>0)
	var joined := false
	for minute in range(1080,1100):
		Clock.state(c)["minute"]=minute
		var existing: Array = []
		for p in eligible.slice(0,20):
			existing=World.npc_party(c,str(p["id"]))
			if not existing.is_empty():
				break
		if existing.size()!=2:
			continue
		# An inferred friend group is not an invitation. Only a captain\'s
		# explicitly open trio with a free slot may receive our request.
		assert(Rules.request_join_party(c,existing)!="JOINED NPC PARTY")
		var leader:=str(existing[0])
		for id in existing: Queue.state(c)["entries"][id]={"since":minute,"until":minute+45}
		var row: Dictionary={"members":existing.duplicate(),"phase":"OPEN","target":2,"role":"AWP","posted":minute,"until":minute+45,"matches":0}
		LFG.state(c)["groups"][leader]=row
		assert(Rules.request_join_party(c,existing)!="JOINED NPC PARTY")
		row["target"]=3
		s["friends"]=existing.duplicate()
		for id in existing:
			var bond := Dialogue.bond(s,id)
			bond["trust"]=100
			bond["chemistry"]=100
			bond["tension"]=0
		var result := Rules.request_join_party(c,existing)
		if result=="JOINED NPC PARTY":
			joined=true
			assert(Rules.request_join_party(c,existing)!="JOINED NPC PARTY")
			LFG.transfer(c,leader,minute)
			for id in existing: Queue.leave(c,str(id),minute)
			break
		LFG.state(c)["groups"].erase(leader)
		for id in existing: Queue.leave(c,str(id),minute)
		s["party_cooldown"]={}
	assert(joined)
	var live := Live.new()
	Clock.state(c)["minute"]=1080
	live.ensure(c,1,18,[],1080)
	var live_groups:=0
	for game in live.state(c)["active"]:
		live_groups+=check_lobby(game["lobby"])
	var a: Dictionary=eligible[0]
	var b: Dictionary=eligible[1]
	assert(Parties.friends(a,b))
	a["career_life"]["relations"][b["id"]]=-2
	b["career_life"]["relations"][a["id"]]=-2
	assert(not Parties.friends(a,b))
	print("PASS: solo lobbies with NPC parties=",marked,"/30, trio allowed, four and five rejected, group join and cooldown, live parties=",live_groups)
	quit()
