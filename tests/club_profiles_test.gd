extends SceneTree

const Occupations = preload("res://scripts/link_occupations.gd")
const World = preload("res://scripts/faceit_world.gd")
const Data = preload("res://scripts/game_data.gd")
const Roles = preload("res://scripts/role_system.gd")
const Names = preload("res://scripts/npc_nicknames.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	World.ensure_world(c,Callable(),false)
	var counts := {}
	var signed := 0
	var registered := {}
	var s: Dictionary
	for p in c.faceit_players:
		if int(p.population_slot)<World.BASE_POPULATION:
			var kind: String=p.development.talent_class
			counts[kind]=int(counts.get(kind,0))+1
		if not str(p.career_life.club).is_empty():
			assert(p.npc_category=="PRO",p.name)
			signed+=1
			registered[p.id]=p.career_life.club
		if p.id=="npc_0043": s=p
	print("Fresh roster ",counts," signed=",signed," AWP=",s.role_skills.AWP," OVR=",s.skill)
	assert(s.name=="s1mple" and s.npc_category=="PRO" and s.development.talent_class=="PRODIGY")
	assert(is_equal_approx(s.role_skills.AWP,97.5) and Roles.mastery_limit(s,"AWP")==99.0)
	assert(signed>=240)
	assert(counts=={"ORDINARY":898,"PROMISING":75,"TALENT":21,"PRODIGY":6})
	for tag in c.club_market.clubs:
		for deal in c.club_market.clubs[tag].roster:
			assert(registered.get(deal.id)==tag)
			registered.erase(deal.id)
	assert(registered.is_empty())
	var legacy: Dictionary=s.duplicate(true)
	legacy.development.erase("pro_specialty_v1")
	legacy.development.talent_class="ORDINARY"
	legacy.development.potential=89.5
	legacy.npc_category="STREAMER"
	legacy.career_life.club="VRS016"
	legacy.career_life.talent=0.8
	legacy.role_skills.AWP=88.966
	legacy.role_matches.AWP=737
	var old := legacy.duplicate(true)
	var creator := {"id":"npc_900002","npc_category":"STREAMER","streamer_pack":true,"career_life":{"club":"CDF"}}
	var other := {"id":"npc_22000","name":"s1mple","npc_category":"FACEIT","career_life":{"club":""}}
	var save := {"faceit_players":[legacy,creator,other],"reference_roles_v3":true,"reference_roles_v5":true,"reference_elo_v2":true}
	World._repair_initial_roles(save)
	assert(legacy.npc_category=="PRO" and legacy.development.talent_class=="PRODIGY")
	assert(legacy.career_life.talent==1.45 and legacy.role_matches==old.role_matches)
	assert(legacy.elo==old.elo and legacy.skill==old.skill and legacy.history==old.history)
	assert(legacy.development.attributes==old.development.attributes)
	assert(is_equal_approx(legacy.role_skills.AWP,97.466))
	assert(other.npc_category=="FACEIT" and not other.has("development"))
	assert(creator.npc_category=="PRO" and creator.streamer_pack)
	assert(Occupations.describe(creator,true).kind=="CS_PRO")
	Names.sync_club_category(creator,"VRS006")
	creator.career_life.club=""
	Names.sync_club_category(creator,"")
	assert(creator.npc_category=="STREAMER" and not creator.has("pre_club_category"))
	Names.sync_club_category(legacy,"")
	assert(legacy.npc_category=="PRO")
	legacy.role_skills.AWP=96.0
	save.erase("club_profiles_v1")
	World._repair_initial_roles(save)
	assert(legacy.role_skills.AWP==96.0)
	print("PASS: professional status, transfer, release, legacy mastery, no repeated bonuses")
	quit()
