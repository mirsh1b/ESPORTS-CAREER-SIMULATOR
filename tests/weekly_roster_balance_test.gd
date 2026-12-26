extends SceneTree

# No match simulation or disk saves. Install historical identities in
# their original slots to exercise loading both v1 and v2 careers.
const Data=preload("res://scripts/game_data.gd")
const World=preload("res://scripts/faceit_world.gd")
const Catalog=preload("res://scripts/russian_streamers.gd")
const Generations=preload("res://scripts/npc_generations.gd")
const A=preload("res://scripts/npc_activity.gd")
const Habits=preload("res://scripts/npc_activity/habits.gd")
const V2_REMOVALS:=["npc_900406","npc_900415"]
const V3_REMOVALS:=["npc_900350","npc_900360","npc_900363","npc_900367","npc_900373","npc_900376","npc_900414"]

func _initialize() -> void:
	_balance()
	_migration()
	print("PASS: weekly choices, fresh slots, v1 and v2 migration, history and reload")
	quit()

func _balance() -> void:
	var p:={"id":"weekly_probe","npc_category":"GRINDER","development":{"age":23}}
	var count:=0
	for day in range(7,14):
		var minutes:=A._grinder_minutes(p,day)
		assert(minutes==0 or (minutes==90 and not A.weekend(day)))
		count+=minutes
		assert(A._grinder_minutes(p,day+7)==minutes)
		assert(A.schedule(p,day)==A._schedule_uncached(p,day,"GRINDER"))
	assert(count==180 and A._grinder_minutes(p,1)==0)
	assert(A.ranked_preference(p,"GRINDER")>1.38)
	assert(A.ranked_preference(p,"CASUAL")<A.ranked_preference(p,"STUDENT"))
	assert(A.ranked_preference(p,"STUDENT")<1.0)
	for kind in ["STUDENT","CASUAL"]:
		assert(is_equal_approx(Habits._ranked_weekend(kind,1.70),1.40))
		assert(Habits._ranked_weekend(kind,1.0)==1.0)
	assert(Habits._ranked_weekend("T1",1.25)==1.25)
	assert(A.ranked_preference(p,"STREAMER")==0.88)
	p["reference_stats"]={"media_pack_v1":true}
	assert(A.ranked_preference(p,"STREAMER")==0.16)
	p["npc_occupation"]="DOTA_PRO"
	assert(A.ranked_preference(p,"STREAMER")==0.55 and A.ranked_preference(p,"T1")==1.0)
	print("PASS: uncapped FACEIT preferences and two weekday extensions")

func _migration() -> void:
	var c:=Data.fresh_career()
	World.ensure_world(c,Callable(),false)
	var people: Array=c["faceit_players"]
	assert(World.roster_complete(people,c))
	var prior:=str(people[1303]["id"])
	assert(prior!="npc_900303")
	var original:={}
	for id in Catalog.REMOVED_MEDIA_IDS:
		var slot:=Catalog.seed_slot(id)
		assert(Catalog.roster_profile(id).is_empty())
		assert(people[slot].has("generation_v2") and people[slot]["id"] not in Catalog.REMOVED_MEDIA_IDS)
		original[people[slot]["id"]]=true
	assert(original.size()==10)
	print("PASS: ten reserved slots, ten unique procedural identities")
	_upgrade(c.duplicate(true),V2_REMOVALS+V3_REMOVALS,false)
	_upgrade(c,V3_REMOVALS,true)

func _upgrade(c: Dictionary,removed: Array,from_v2: bool) -> void:
	var people: Array=c["faceit_players"]
	var prior:=str(people[1303]["id"])
	var before:={}
	for person in people: before[int(person["population_slot"])]=person["id"]
	for id in removed:
		var slot:=Catalog.seed_slot(id)
		var legacy: Dictionary=people[slot]
		legacy["id"]=id
		legacy["npc_category"]="STREAMER"
		legacy["matches"]=1
		legacy["history"]=[{"day":2,"id":id,"rating":1.1}]
		legacy.erase("generation_v2")
	c["day"]=5
	c.erase(Catalog.MEDIA_MIGRATION_KEY)
	if not from_v2: c.erase("catalog_media_removed_v2")
	assert(c["catalog_media_removed_v1"])
	var entries:={}
	for id in removed: entries[id]={}
	c["shared_faceit_queue"]={"entries":entries,"cooldown":{}}
	c["link_groups"]={"groups":{"probe":{"members":removed+[prior]}}}
	var state:=Generations.state(c)
	var births:=int(state["newcomers"])
	var retired:=int(state["retired_count"])
	var added:=int(state["elo_added"])
	World.ensure_world(c,Callable(),false)
	assert(c.get(Catalog.MEDIA_MIGRATION_KEY,false))
	assert(c["shared_faceit_queue"]["entries"].is_empty())
	assert(c["link_groups"]["groups"]["probe"]["members"]==[prior])
	assert(World.roster_complete(c["faceit_players"],c))
	assert(int(state["newcomers"])==births+removed.size() and int(state["retired_count"])==retired+removed.size())
	var minted:=0
	for slot in before:
		var person: Dictionary=c["faceit_players"][slot]
		var id: String=before[slot]
		if Catalog.seed_identity(slot) in removed:
			id=Catalog.seed_identity(slot)
			assert(person["id"] not in Catalog.REMOVED_MEDIA_IDS and person["generation_v2"]!=null)
			assert(person["history"].is_empty() and person["matches"]==0)
			minted+=int(person["elo"])
			var old:=Generations.archived(c,id)
			assert(old["retirement_reason"]=="CATALOG_REMOVED" and old["matches"]==1)
			assert(old["history"][0]["id"]==id and old["history"][0]["rating"]==1.1)
		else:
			assert(person["id"]==id)
	assert(int(state["elo_added"])==added+minted)
	var again:=c.duplicate(true)
	World.ensure_world(again,Callable(),false)
	assert(again["npc_generations"]==c["npc_generations"])
	for slot in before: assert(again["faceit_players"][slot]["id"]==c["faceit_players"][slot]["id"])
	assert(again["faceit_players"][1303]["id"]==prior)
