extends SceneTree
const Data=preload("res://scripts/game_data.gd")
const World=preload("res://scripts/faceit_world.gd")
const Market=preload("res://scripts/club_market.gd")

func _initialize()->void:
	var c:=Data.fresh_career()
	World.ensure_world(c,Callable(),false)
	var s:=Market.state(c)
	var index:=Market._profile_index(c)
	var found:={}
	var used:={}
	for b in s.clubs.values():
		for d in b.roster:
			assert(not used.has(d.id))
			used[d.id]=true
			if Market.BCG_ROLES.has(d.id):
				assert(b.tag=="BCG" and d.role==Market.BCG_ROLES[d.id],str([b.tag,d.id,d.role]))
				found[index[d.id].get("public_handle",index[d.id].name)]=true
	assert(found.size()==5 and found.has_all(["s1mple","Magisk","asap","Senzu","mzinho"]),str(found))
	assert(s.clubs.BCG.bcg_recruitment_v1.pending.is_empty())
	print("PASS: BC.Game ",found," unique contracts ",used.size())
	# Old careers can have returned veterans/staff beyond the catalog.
	var legacy:=Data.fresh_career()
	var rows:Array=c.faceit_players.slice(0,1495)
	var extra:Dictionary=rows[0].duplicate(true)
	extra.id="npc_staff_legacy"
	extra.public_return_extra_v1=true
	extra.population_slot=1495
	extra.name="legacy_staff"
	rows.append(extra)
	legacy.faceit_players=rows
	World.ensure_world(legacy,Callable(),false)
	assert(World.roster_complete(legacy.faceit_players,legacy))
	assert(legacy.faceit_players[1495].id=="npc_900495" and legacy.faceit_players[1496].id=="npc_900496")
	assert(legacy.faceit_players[1497].id==extra.id and extra.population_slot==1497)
	var minted:=int(legacy.faceit_accounts.minted_elo)
	World.ensure_world(legacy,Callable(),false)
	assert(legacy.faceit_players.size()==1498 and int(legacy.faceit_accounts.minted_elo)==minted)
	print("PASS: preserved extra identity and no duplicate on second load")
	quit()
