extends SceneTree
const V = preload("res://scripts/visual_assets.gd")
const S = preload("res://scripts/russian_streamers.gd")
const G = preload("res://scripts/npc_generations.gd")
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
func _initialize():
    call_deferred("verify")
func verify():
    var ids = ["npc_0361","npc_0395","npc_0869","npc_0507","npc_0527","npc_0537","npc_0604","npc_0642","npc_0815","npc_0816","npc_0818","npc_0820","npc_0821","npc_0823","npc_0824","npc_0825","npc_0827","npc_900255","npc_900256","npc_900257","npc_900258","npc_900259","npc_900261","npc_900262","npc_900263","npc_0008","npc_0009","npc_0045","npc_0073","npc_0325","npc_0299","npc_0333","npc_0826","npc_900260"]
    for id in ids:
        var texture = V.portrait(id)
        assert(texture != null and texture.get_width()==256, id)
        assert(texture.get_image().get_data()==load("res://assets/facepack/"+id+".webp").get_image().get_data(),id)
    print("PASS 34 portraits")
    assert(S.roster_profile("npc_900327").is_empty())
    var c = Data.fresh_career()
    World.ensure_world(c)
    var slot = S.seed_slot("npc_900327")
    var people = c.faceit_players
    var prev = people[slot-1].id
    var after = people[slot+1].id
    assert(people[slot].has("generation_v2"))
    people[slot].id="npc_900327"
    people[slot].name="Old NPC"
    c.erase("catalog_media_removed_v2")
    c.catalog_media_removed_v1=true
    G.remove_catalog_media(c,1)
    assert(c.catalog_media_removed_v2)
    assert(people[slot].id!="npc_900327" and people[slot].has("generation_v2"))
    assert(prev==people[slot-1].id and after==people[slot+1].id)
    var replacement=people[slot].id
    G.remove_catalog_media(c,2)
    assert(people[slot].id==replacement)
    print("PASS catalog migration ",slot," ",replacement)
    quit()
