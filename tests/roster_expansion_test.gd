extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
const Bio = preload("res://scripts/player_bio.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Names = preload("res://scripts/npc_nicknames.gd")
const Personality = preload("res://scripts/npc_chat_personality.gd")
const Personas = preload("res://scripts/link_profile_personas.gd")
const Expansion = preload("res://scripts/roster_expansion.gd")
const Activity = preload("res://scripts/npc_activity.gd")

func _initialize() -> void:
	assert(Expansion.DATA.size()==Expansion.COUNT,"Expansion COUNT must match append-only DATA entries")
	_nickname_regression()
	var c := Data.fresh_career()
	World.ensure_world(c)
	assert(World.POPULATION==Streamers.TOTAL and Streamers.TOTAL==Streamers.LEGACY_TOTAL+Expansion.COUNT and World.roster_complete(c["faceit_players"],c))
	var ids := {}
	var names := {}
	var counts := {}
	var lore := {}
	for p in c["faceit_players"]:
		assert(not ids.has(p["id"]) and not names.has(str(p["name"]).to_lower()))
		ids[p["id"]]=true
		names[str(p["name"]).to_lower()]=true
		if int(p.get("population_slot",0))<Streamers.LEGACY_TOTAL: continue
		if Streamers.seed_identity(int(p["population_slot"])) in Streamers.REMOVED_MEDIA_IDS:
			assert(p["id"] not in Streamers.REMOVED_MEDIA_IDS and p.has("generation_v2"))
			continue
		var source := Streamers.roster_profile(str(p["id"]))
		assert(p["npc_category"]==source["category"])
		assert(Attributes.talent_class(str(p["id"]))==str(source.get("talent","ORDINARY")))
		assert(p.has("career_life") and p.has("development") and p.has("role_skills"))
		counts[p["npc_category"]]=int(counts.get(p["npc_category"],0))+1
		var ru := Bio.describe(p,"ru")
		var en := Bio.describe(p,"en")
		assert(str(ru["text"]).length()>=120 and str(en["text"]).length()>=120)
		assert(not lore.has(ru["text"]))
		lore[ru["text"]]=true
		assert(ru["kind"]==("FICTION" if p["npc_category"]=="FACEIT" or (p["npc_category"]=="ATHLETE" and int(source.get("source_elo",0))==0) or str(p["id"])=="npc_900130" or bool(source.get("media_pack_v1",false)) else "REFERENCE"))
		assert(Bio.describe({"id":p["id"],"is_alias":true},"ru")["kind"]=="PRIVATE")
	# Real names and birth dates, explicitly fictional Counter-Strike profiles.
	for spec in [["npc_900151","Cristiano Ronaldo","1985-02-05"],["npc_900152","Lionel Messi","1987-06-24"]]:
		var star := World.profile(c,str(spec[0]))
		var source := Streamers.roster_profile(str(spec[0]))
		assert(not star.is_empty() and star["name"]==spec[1])
		assert(source["reference_status"]=="ESTIMATE" and source["source_elo"]==0 and not source["role_known"])
		assert(Bio.describe(star,"ru")["kind"]=="FICTION")
		assert(star["development"]["birth_reference_quality"]=="PUBLIC BIRTH DATE")
		assert(star["development"]["birth_reference_v1"]==str(spec[2]))
		assert(int(star["matches"])>0 and not star["history"].is_empty())
	var activity = preload("res://scripts/npc_activity.gd")
	var art = preload("res://scripts/visual_assets.gd")
	for id in ["npc_900151","npc_900152","npc_900153","npc_900154"]:
		var star := World.profile(c,id)
		assert(star["npc_category"]=="ATHLETE")
		assert(star["development"]["talent_class"]=="TALENT")
		assert(Attributes.prospect_kind(star)=="TALENT")
		assert(is_equal_approx(Attributes.talent_rate(star["development"]),1.2))
		# Legacy migration changes potential, not earned ability or rating.
		var old_star: Dictionary = star.duplicate(true)
		old_star["development"]["talent_class"]="ORDINARY"
		old_star["development"]["potential"]=55.0
		var before_attributes: Dictionary = old_star["development"]["attributes"].duplicate(true)
		var before_maps: Dictionary = old_star["development"]["maps"].duplicate(true)
		var before_roles: Dictionary = old_star["role_skills"].duplicate(true)
		var before_elo: int = int(old_star["elo"])
		var before_history: Array = old_star["history"].duplicate(true)
		var migrated := Attributes.ensure(old_star)
		assert(migrated["talent_class"]=="TALENT" and float(migrated["potential"])>=89.0)
		assert(migrated["attributes"]==before_attributes and migrated["maps"]==before_maps)
		assert(old_star["role_skills"]==before_roles and int(old_star["elo"])==before_elo and old_star["history"]==before_history)
		# A real match with a non-20th match index grants training credit.
		old_star["matches"]=1
		var key: String = Attributes.ROLE_KEYS[str(old_star["preferred_role"])][0]
		var before_gain: float = float(migrated["attributes"][key])
		Attributes.practice(old_star,"MIRAGE",str(old_star["preferred_role"]),1.1,true)
		assert(float(migrated["attributes"][key])>before_gain)
		assert(int(old_star["elo"])==before_elo)

		assert(activity.display_category(star)=="ATHLETE")
		assert(art.character_texture(id)!=null)
		var total := 0
		for day in range(1,31):
			var window: Vector2i=activity.schedule(star,day)
			var quota: int=activity.daily_limit(star,day)
			total+=quota
			assert(quota<=3 and not activity.can_play(c,star,day,10*60))
			assert(not activity.can_play(c,star,day,10*60,true))
			if window==Vector2i.ZERO: assert(quota==0)
		assert(total>0)
	print("PASS: four athlete identities, avatars, sports commitments and 30-day quota schedules")
	var expected_categories := {}
	for slot in range(Streamers.LEGACY_TOTAL,Streamers.TOTAL):
		if Streamers.identity(slot) in Streamers.REMOVED_MEDIA_IDS: continue
		var category := str(Streamers.roster_profile(Streamers.identity(slot))["category"])
		expected_categories[category]=int(expected_categories.get(category,0))+1
	assert(counts==expected_categories)
	var legacy: Dictionary=c.duplicate(true)
	legacy["faceit_players"]=legacy["faceit_players"].slice(0,1030)
	legacy.erase("roster_expansion_v1")
	var before: Array=legacy["faceit_players"].duplicate(true)
	World.ensure_world(legacy)
	assert(legacy["faceit_players"].size()==World.POPULATION)
	for i in range(1030):
		assert(legacy["faceit_players"][i]==before[i],"Existing NPC changed: %d"%i)
	for i in range(1030,World.POPULATION):
		assert(legacy["faceit_players"][i]["matches"]==0)
		assert(legacy["faceit_players"][i]["history"].is_empty())
	# Previous 1131-slot roster migrates in place, preserving all existing players.
	var previous: Dictionary=c.duplicate(true)
	previous["faceit_players"]=previous["faceit_players"].slice(0,1131)
	var old_players: Array=previous["faceit_players"].duplicate(true)
	World.ensure_world(previous)
	assert(previous["faceit_players"].size()==World.POPULATION)
	for i in range(1131):
		assert(previous["faceit_players"][i]==old_players[i],"Legend migration changed existing slot: %d"%i)
	for i in range(1131,1141):
		var p: Dictionary=previous["faceit_players"][i]
		var source := Streamers.roster_profile(str(p["id"]))
		assert(p["matches"]==0 and p["history"].is_empty())
		assert(source.has("legend_stats") and p["development"]["birth_reference_quality"]=="PUBLIC BIRTH DATE")
		assert(Attributes.ProGame.level(p["development"])>=80.0)
		assert(p["preferred_role"]==source["role"])
		var before_stats: Dictionary=p["development"]["attributes"].duplicate(true)
		Attributes.ensure(p)
		assert(p["development"]["attributes"]==before_stats)
		assert(Bio.describe(p,"ru")["kind"]=="REFERENCE")
	# Preserve the complete previous 1141-player roster when media players join.
	var media_save: Dictionary=c.duplicate(true)
	media_save["faceit_players"]=media_save["faceit_players"].slice(0,1141)
	var media_before: Array=media_save["faceit_players"].duplicate(true)
	World.ensure_world(media_save)
	assert(media_save["faceit_players"].size()==World.POPULATION)
	for i in range(1141):
		assert(media_save["faceit_players"][i]==media_before[i],"Media migration changed existing slot: %d"%i)
	for i in range(1141,1151):
		var p: Dictionary=media_save["faceit_players"][i]
		var source := Streamers.roster_profile(str(p["id"]))
		assert(p["npc_category"]=="STREAMER" and p["matches"]==0 and p["history"].is_empty())
		assert(source.has("legend_stats") and p["preferred_role"]==source["role"])
		assert(p["development"]["signature_style"]==source["legend_stats"]["style"])
		assert(Bio.describe(p,"ru")["kind"]=="REFERENCE")
		var before_stats: Dictionary=p["development"]["attributes"].duplicate(true)
		Attributes.ensure(p)
		assert(p["development"]["attributes"]==before_stats)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(legacy))
	World.ensure_world(saved)
	assert(saved["faceit_players"].size()==World.POPULATION)
	for i in range(World.POPULATION):
		assert(saved["faceit_players"][i]["id"]==legacy["faceit_players"][i]["id"])
	var reordered := c.duplicate(true)
	var moved: Dictionary=reordered["faceit_players"].pop_at(Streamers.seed_slot("npc_900130"))
	reordered["faceit_players"].append(moved)
	reordered.erase("population_schema_v4")
	var before_reorder: Array=c["faceit_players"].duplicate(true)
	World.ensure_world(reordered)
	assert(World.roster_complete(reordered["faceit_players"],reordered))
	assert(reordered["faceit_players"]==before_reorder,"Reordering changed NPC data")
	# A missing named slot is restored by identity, not by guessing a count.
	var gap := c.duplicate(true)
	var missing_slot := Streamers.LEGACY_TOTAL
	var missing_id := str(gap["faceit_players"][missing_slot]["id"])
	gap["faceit_players"].remove_at(missing_slot)
	gap.erase("population_schema_v4")
	var retained_id := str(gap["faceit_players"][missing_slot]["id"])
	var retained: Dictionary=gap["faceit_players"][missing_slot].duplicate(true)
	World.ensure_world(gap)
	assert(World.roster_complete(gap["faceit_players"],gap))
	assert(gap["faceit_players"][missing_slot]["id"]==missing_id)
	var after := World.profile(gap,retained_id)
	assert(after["elo"]==retained["elo"] and after["matches"]==retained["matches"] and after["history"]==retained["history"])
	# A predecessor from the old broken template was retired using a shifted
	# array index. Its live successor must not disappear during slot repair.
	var shifted := c.duplicate(true)
	var late_slot := Streamers.seed_slot("npc_900130")
	var original: Dictionary=shifted["faceit_players"][late_slot+1]
	var original_id := str(original["id"])
	var successor: Dictionary=original.duplicate(true)
	successor["id"]="npc_50000"
	successor["name"]="migration_successor50000"
	successor["population_slot"]=late_slot
	successor["debut_day"]=2
	successor["elo"]=1733
	successor["matches"]=123
	shifted["npc_generations"]={"retired":{original_id:original.duplicate(true)}}
	shifted["npc_generations"]["retired"][original_id]["retired_day"]=2
	shifted["faceit_players"][late_slot+1]=successor
	shifted["faceit_players"].append(shifted["faceit_players"].pop_at(late_slot))
	shifted.erase("population_schema_v4")
	var saved_history: Array=successor["history"].duplicate(true)
	World.ensure_world(shifted)
	assert(World.roster_complete(shifted["faceit_players"],shifted))
	var survivor := World.profile(shifted,"npc_50000")
	assert(not survivor.is_empty() and survivor["elo"]==1733 and survivor["matches"]==123 and survivor["history"]==saved_history)
	assert(survivor["population_slot"]==late_slot+1)
	assert(World.profile(shifted,original_id).has("retired_day"))
	print("PASS: displaced generation identity and history preserved")
	# Actual pre-patch 1155-slot save: append without modifying old histories.
	var pre_patch := c.duplicate(true)
	pre_patch["faceit_players"]=pre_patch["faceit_players"].slice(0,1155)
	var original_roster: Array=pre_patch["faceit_players"].duplicate(true)
	World.ensure_world(pre_patch)
	assert(pre_patch["faceit_players"].size()==World.POPULATION)
	assert(pre_patch["faceit_players"].slice(0,1155)==original_roster)
	for slot in range(1155,1300):
		var added: Dictionary=pre_patch["faceit_players"][slot]
		assert(added["id"]==Streamers.seed_identity(slot) and added["npc_category"]=="FACEIT")
		assert(added["matches"]==0 and added["history"].is_empty())
		assert(added.has("career_life") and added.has("development") and added.has("role_skills"))
	var expanded_once: Array=pre_patch["faceit_players"].duplicate(true)
	World.ensure_world(pre_patch)
	assert(pre_patch["faceit_players"]==expanded_once)
	print("PASS: 1155 -> ",World.POPULATION," migration preserves existing records and appends 145 FACEIT and ",Streamers.TOTAL-1300," media identities")
	# MEDIA PACK: preserve the entire old 1300-slot roster and append only
	# the new identities. They start empty, even when the save is mid-career.
	var media_legacy := pre_patch
	expanded_once.clear()
	media_legacy["faceit_players"]=media_legacy["faceit_players"].slice(0,1300)
	var media_original: Array=media_legacy["faceit_players"].duplicate(true)
	var old_minted:=int(media_legacy.get("faceit_accounts",{}).get("minted_elo",0))
	World.ensure_world(media_legacy)
	assert(media_legacy["faceit_players"].size()==Streamers.TOTAL)
	assert(media_legacy["faceit_players"].slice(0,1300)==media_original)
	var minted:=0
	var media_count:=0
	var goals: Dictionary={}
	for slot in range(1300,Streamers.TOTAL):
		var p: Dictionary=media_legacy["faceit_players"][slot]
		var id: String=Streamers.seed_identity(slot)
		if id in Streamers.REMOVED_MEDIA_IDS:
			assert(p["id"]!=id and p.has("generation_v2"))
			minted+=int(p["elo"])
			continue
		var source:=Streamers.roster_profile(id)
		if id in ["npc_900495","npc_900496"]:
			assert(p.id==id and p.npc_category=="PRO" and p.public_handle==source.name)
			assert(p.matches==0 and p.history.is_empty() and p.preferred_role==source.role)
			minted+=int(p.elo)
			continue
		assert(p["id"]==id and p["npc_category"]=="STREAMER")
		assert(p["matches"]==0 and p["history"].is_empty())
		assert(p["preferred_role"]==source["role"])
		if bool(source.get("cs2_media_guest_v1",false)):
			assert(p.get("faceit_no_account") and p["elo"]==0 and not p.has("faceit_account_uid"))
			assert(source["reference_status"]=="PUBLIC_PARTICIPATION" and not source.has("source_elo"))
			continue
		# Evgeniy25CM was added as a sourced FACEIT profile between media-pack
		# append batches. Keep him in the world, but do not misclassify him as
		# a fictional media personality or require a media-only dialogue pack.
		if not bool(source.get("media_pack_v1",false)):
			assert(source["reference_status"]=="PUBLIC_ELO" and int(source.get("source_elo",0))>0)
			assert(p["reference_stats"].get("source_elo")==source["source_elo"])
			assert(Bio.describe(p,"ru")["kind"]=="REFERENCE" and Bio.describe(p,"en")["kind"]=="REFERENCE")
			continue
		media_count+=1
		assert(Bio.describe(p,"ru")["kind"]=="FICTION" and Bio.describe(p,"en")["kind"]=="FICTION")
		if id=="npc_900422":
			assert(source["reference_status"]=="PUBLIC_ELO" and int(source["source_elo"])==2008 and source["source_elo_date"]=="2025-07-31")
		else:
			assert(source["reference_status"]=="FICTION")
		assert(p["development"]["signature_style"]==source["legend_stats"]["style"])
		assert(p.get("link_identity",{}).get("link_uid","")!="")
		var media_trait:=Personality.traits(id)
		assert(media_trait["curated"] and media_trait["style"]==source["media_traits"][0] and media_trait["ambition"]==source["media_traits"][3])
		var goal:=Personality.media_goal(id)
		assert(goal.size()==2 and not goals.has(goal[0]))
		goals[goal[0]]=true
		assert(Personas.phrase(p,"GENERAL",1,"ru").contains(goal[0]))
		assert(Personality.media_goal("npc_alt_"+id.trim_prefix("npc_")+"_1").is_empty())
		minted+=int(p["elo"])
	assert(media_count==169,"Expected 169 fictional media-pack NPCs; removed slots are now procedural")
	# Dota professions are independent of the five ordinary CS roles.
	var dota_pro:=0
	var dota_streamer:=0
	for slot in range(Streamers.seed_slot("npc_900422"),Streamers.seed_slot("npc_900471")+1):
		var person: Dictionary=media_legacy["faceit_players"][slot]
		var source:=Streamers.roster_profile(str(person["id"]))
		assert(person["npc_occupation"]==source["occupation"])
		assert(person["preferred_role"] in Attributes.ROLES)
		assert(not Activity.dota_occupation_label(person,true).is_empty())
		if source["occupation"]=="DOTA_PRO": dota_pro+=1
		else:
			assert(source["occupation"]=="DOTA_STREAMER")
			dota_streamer+=1
		for topic in ["HELLO","PLAY","PARTY_ACCEPT","PARTY_DECLINE","BUSY"]:
			assert(source["media_dialogue"][topic]["ru"].size()==2 and source["media_dialogue"][topic]["en"].size()==2)
	assert(dota_pro==40 and dota_streamer==10)
	var old_person: Dictionary=media_legacy["faceit_players"][Streamers.seed_slot("npc_900422")]
	var old_elo:=int(old_person["elo"])
	var old_stats: Dictionary=old_person["development"].duplicate(true)
	old_person["npc_occupation"]="PERFORMER"
	old_person["npc_occupation_label_ru"]="Киберспортсмен Dota 2"
	media_legacy.erase("dota_occupation_v1")
	World._migrate_dota_metadata(media_legacy)
	assert(old_person["npc_occupation"]=="DOTA_PRO" and old_person["npc_occupation_label_ru"]=="Профессиональный игрок в Доту")
	assert(old_person["elo"]==old_elo and old_person["development"]==old_stats)
	assert(int(media_legacy["faceit_accounts"]["minted_elo"])==old_minted+minted)
	var media_once: Array=media_legacy["faceit_players"].duplicate(true)
	World.ensure_world(media_legacy)
	assert(media_legacy["faceit_players"]==media_once)
	assert(int(media_legacy["faceit_accounts"]["minted_elo"])==old_minted+minted)
	print("PASS: 1300 -> ",Streamers.TOTAL," fictional creator expansion and stable private identities")
	var once: Array=legacy["faceit_players"].duplicate(true)
	World.ensure_world(legacy)
	assert(legacy["faceit_players"]==once)
	print("PASS: expanded roster ",World.POPULATION,", bilingual lore, preserved legacy slots; ",counts)
	quit()


func _nickname_regression() -> void:
	var keys := {}
	for slot in range(Streamers.TOTAL):
		var id := "npc_%04d"%slot if slot<Streamers.BASE_POPULATION else Streamers.identity(slot)
		if id in Streamers.REMOVED_MEDIA_IDS:
			assert(Streamers.roster_profile(id).is_empty())
			continue
		var nickname := Names.for_index(slot) if slot<Streamers.BASE_POPULATION else str(Streamers.roster_profile(id)["name"])
		var key := Names.similarity_key(nickname)
		assert(not key.is_empty())
		if keys.has(key):
			assert(keys[key]=="npc_0000" and id=="npc_0115","Similar roster name: "+nickname)
		else:
			keys[key]=id
	assert(Names.SIMILAR_NICK_OLD.size()==61)
	var c := {"faceit_players":[],"player_name":"DeltaFlick","faceit_accounts":{"own":{"a":{"name":"KotikNaB"}},"npc":{"b":{"name":"CrowPulse"}}},"npc_generations":{"retired":{},"retired_aliases":{}}}
	for id in Names.SIMILAR_NICK_OLD:
		var old := str(Names.SIMILAR_NICK_OLD[id])
		c["faceit_players"].append({"id":id,"name":old,"elo":2345,"skill":71.2,"matches":77,"history":[{"name":old,"score":13}],"faceit_name":old})
	c["faceit_players"].append({"id":"npc_0210","name":"alpha","elo":3000})
	var snapshot: Array = c["faceit_players"].duplicate(true)
	Names.migrate_similar(c)
	var used := {}
	for i in range(c["faceit_players"].size()):
		var p: Dictionary = c["faceit_players"][i]
		var old: Dictionary = snapshot[i]
		var key := Names.similarity_key(str(p["name"]))
		assert(not used.has(key))
		used[key]=true
		assert(p["id"]==old["id"] and p["elo"]==old["elo"])
		if Names.SIMILAR_NICK_OLD.has(p["id"]):
			assert(p["name"]!=old["name"] and p["faceit_name"]==p["name"])
			assert(p["matches"]==old["matches"] and p["skill"]==old["skill"] and p["history"]==old["history"])
		else: assert(p==old)
	assert(not used.has(Names.similarity_key("DeltaFlick")) and not used.has(Names.similarity_key("KotikNaB")) and not used.has(Names.similarity_key("CrowPulse")))
	var migrated: Array = c["faceit_players"].duplicate(true)
	Names.migrate_similar(c)
	assert(c["faceit_players"]==migrated)
	print("PASS: nickname normalization, 61 targeted migrations, preserved histories and reserved accounts")
