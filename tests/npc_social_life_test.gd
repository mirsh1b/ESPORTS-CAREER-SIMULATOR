extends SceneTree
const Parties = preload("res://scripts/npc_parties.gd")
const Schema = preload("res://scripts/save_schema.gd")
const World = preload("res://scripts/living_world.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Roles = preload("res://scripts/role_system.gd")

func person(id: String,elo: int,club: String="") -> Dictionary:
	return {"id":id,"elo":elo,"career_life":{"relations":{},"club":club}}

func _initialize() -> void:
	var a := person("a",4000,"NAVI")
	var b := person("b",2800,"NAVI")
	var c := person("c",3300,"NAVI")
	assert(Parties.friends(a,b))
	for i in range(10):
		Parties.interact(a,b,1,1,true,true)
	var row := Parties.bond(a,b)
	assert(row["games"]==10 and row["wins"]==10 and row["trust"]>=90)
	assert(row==Parties.bond(b,a))
	Parties.interact(a,b,2,-2,true,false)
	assert(Parties.friends(a,b) and Parties.bond(a,b)["games"]==11)
	for i in range(8):
		Parties.interact(a,b,3,-2,true,false)
	row=Parties.bond(a,b)
	assert(row["status"]=="FORMER" and row["cooldown"]==17)
	assert(not Parties.can_group(a,b,3))
	for i in range(20):
		Parties.interact(a,b,10,2)
	assert(not Parties.friends(a,b),"Cooldown must not be bypassed by positive contact")
	Parties.interact(a,b,17,1)
	assert(Parties.friends(a,b))
	var restored: Array=JSON.parse_string(JSON.stringify([a,b,c]))
	assert(Parties.bond(restored[0],restored[1])==Parties.bond(a,b))
	assert(Parties.bond(restored[1],restored[0])==Parties.bond(a,b))
	var players: Array=[a,b,c]
	for i in range(60):
		# Group formation requires physical FACEIT owners. An unprefixed
		# fixture ID is rejected before the relationship check.
		var p:=person("npc_%04d"%i,2600+i*30,"team%d"%floori(float(i)/5.0))
		players.append(p)
	var feuding := [person("npc_7100",2000,"T"),person("npc_7101",2000,"T"),person("npc_7102",2000,"T")]
	feuding[0]["career_life"]["relations"][feuding[2].id]=-1
	feuding[2]["career_life"]["relations"][feuding[0].id]=-1
	feuding[0]["faceit_social"]={"blocked":[feuding[2].id]}
	for day in range(1,21):
		for group in Parties.form(feuding,day,1080):
			assert(group.size()==2)
	var first:=Parties.form(players,20,1080)
	assert(not first.is_empty())
	assert(first==Parties.form(players,20,1120))
	var seen:={}
	for group in first:
		assert(group.size() in [2,3])
		for p in group:
			assert(not seen.has(p["id"]))
			seen[p["id"]]=true
	var peers: Array=[]
	for i in range(40):
		var peer:=person("new%d"%i,3900)
		peers.append(peer)
		Parties.interact(a,peer,30,2)
	assert(a["career_life"]["social_bonds"].size()==41,"NPCs must retain all distinct social bonds, not stop at an arbitrary contact count.")
	var retired:=person("retired_peer",3900)
	Parties.interact(a,retired,31,2)
	var by_id: Dictionary={"a":a,"b":b}
	for peer in peers: by_id[peer["id"]]=peer
	Schema.normalize_npc_contacts(by_id)
	Schema.reconcile_npc_bonds(by_id)
	assert(a["career_life"]["social_bonds"].size()==42,"Save normalization must preserve all active and retired social memories.")
	assert(a["career_life"]["social_bonds"].has("retired_peer"),"Retirement must not erase the surviving NPC's historical relationship.")
	Parties.record_ranked(a,1,32)
	Parties.sanction({},a,33,true)
	assert(a["community_reputation_history"].size()==2 and a["community_reputation_history"][-1]["reason"]=="CHEATING","Reputation changes must retain their full event history.")
	for i in range(20):
		var relation_peer:=person("relation_peer_%d"%i,2500+i)
		World._link(a,relation_peer,1)
	assert(a["career_life"]["relations"].size()>=20,"Legacy relation-score map must not stop accepting contacts at 12.")
	World.social_day({"living_world":{"events":[]}},700,{"a":a})
	assert(a["career_life"]["social_bonds"].has("retired_peer"),"A weekly social pass must not erase a retired person's historical bond.")
	var retiree:=person("retired_life_test",3900)
	retiree["skill"]=70.0
	retiree["day"]=1
	retiree["retired_day"]=1
	Attributes.ensure(retiree,"retired_life_test")
	Roles.init_profile(retiree)
	var retired_world: Dictionary={"world_seed":7,"living_world":{"events":[]}}
	assert(World._advance_retired_person(retired_world,retiree,2),"Retired NPC must continue its post-career life simulation.")
	assert(retiree["day"]==2 and retiree["condition"]["history"].size()==1)
	assert(int(retiree["development"]["age_day"])>=2)
	assert(not World._advance_retired_person(retired_world,retiree,2),"A retired NPC must not be advanced twice on the same day.")
	print("PASS: trust, conflicts, unlimited bonds, retired contacts, post-career aging, condition history and reputation history.")
	quit()
