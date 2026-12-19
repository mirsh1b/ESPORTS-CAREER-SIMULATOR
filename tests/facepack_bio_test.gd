extends SceneTree
const Bio = preload("res://scripts/player_bio.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const Streamers = preload("res://scripts/russian_streamers.gd")
func _initialize() -> void:
	var real := Bio.describe({"id":"npc_0030"},"ru")
	assert(real["kind"]=="VERIFIED" and not str(real["source"]).is_empty())
	assert(Bio.describe({"id":"npc_0038"},"en")["kind"]=="VERIFIED")
	assert(Bio.describe({"id":"npc_0019"},"ru")["kind"]=="VERIFIED")
	var f := {"id":"npc_0000","preferred_role":"ENTRY"}
	assert(Bio.describe(f,"ru")==Bio.describe(f,"ru"))
	assert(Bio.describe(f,"ru")["kind"]=="FICTION")
	assert(str(Bio.describe(f,"ru")["text"]).begins_with("s0n1c"))
	assert(Bio.describe({"id":"npc_0030","is_alias":true},"ru")["kind"]=="PRIVATE")
	assert(Bio.describe({"id":"npc_900000"},"ru")["kind"]=="VERIFIED")
	assert(Art.facepack_texture("npc_alt_0030_1")==null)
	assert(Art.facepack_texture("npc_../../outside")==null)
	assert(Art.avatar("npc_0000")!=null)
	var distinct := {}
	for id in ["npc_0000","npc_0001","npc_0002","npc_0003"]:
		var illustration := Art.character_texture(id)
		assert(illustration != null and illustration.get_width()==300)
		assert(Art.character_texture(id)==illustration)
		var digest := illustration.get_image().get_data().hex_encode().sha256_text()
		assert(not distinct.has(digest))
		distinct[digest] = true
	assert(Art.character_texture("npc_0030")==null)
	assert(Art.character_texture("npc_alt_0000_1")==null)
	assert(Bio.describe({"id":"npc_0023"},"ru")["kind"]=="VERIFIED")
	var verified_ru := {}
	var verified_en := {}
	var min_real_length := 10000
	var fictional_ru := {}
	var fictional_en := {}
	var factual_count := 0
	var reference_count := 0
	for slot in range(Streamers.TOTAL):
		var id := "npc_%04d" % slot if slot < Streamers.BASE_POPULATION else Streamers.identity(slot)
		var reference_profile := Streamers.lookup_profile(id)
		var fictional_athlete := str(reference_profile.get("category", "")) == "ATHLETE" and int(reference_profile.get("source_elo", 0)) == 0
		var is_real := id!="npc_900130" and not fictional_athlete and not bool(reference_profile.get("media_pack_v1",false)) and (Nicknames.REAL_PROFILES.has(id) or not reference_profile.is_empty())
		var p := {"id":id,"preferred_role":"ENTRY"}
		var ru := Bio.describe(p,"ru")
		var en := Bio.describe(p,"en")
		assert(str(ru["text"]).length()>40 and str(en["text"]).length()>40)
		assert(ru["kind"]==en["kind"])
		assert(Bio.describe({"id":id,"preferred_role":"AWP"},"ru")==ru)
		if is_real:
			assert(ru["kind"] in ["VERIFIED","REFERENCE"])
			if ru["kind"]=="VERIFIED":
				var entry: Dictionary = Bio.VERIFIED[id]
				var expected := str(Nicknames.NAMES[slot]) if slot < Streamers.BASE_POPULATION else str(Streamers.lookup_profile(id).get("name",""))
				assert(str(entry["name"]).to_lower()==expected.to_lower(),"Biography identity mismatch: "+id)
				assert(str(ru["source"]).begins_with("https://") and ru["source"]==en["source"])
				assert(not verified_ru.has(ru["text"]) and not verified_en.has(en["text"]),"Duplicate real biography: "+id)
				assert(Bio.describe({"id":id,"is_alias":true},"ru")["kind"]=="PRIVATE")
				assert(Bio.describe({"id":id,"is_alias":true},"en")["kind"]=="PRIVATE")
				verified_ru[ru["text"]]=true
				verified_en[en["text"]]=true
				min_real_length=mini(min_real_length,str(ru["text"]).length())
				factual_count += 1
			else:
				assert(str(ru["text"]).contains("ESPORTS CAREER SIMULATOR"))
				reference_count += 1
		else:
			assert(ru["kind"]=="FICTION")
			assert(str(ru["text"]).length()>=120 and str(en["text"]).length()>=120,"Fictional lore too short: "+id)
			assert(not fictional_ru.has(ru["text"]) and not fictional_en.has(en["text"]))
			fictional_ru[ru["text"]] = true
			fictional_en[en["text"]] = true
	assert(factual_count+reference_count+fictional_ru.size()==Streamers.TOTAL)
	assert(factual_count==396 and reference_count==71 and fictional_ru.size()==Streamers.TOTAL-467)
	assert(Bio.VERIFIED.size()==396 and verified_ru.size()==396 and verified_en.size()==396)
	print("BIOGRAPHY AUDIT: 396 stable identities, unique bilingual texts, HTTPS sources, alias privacy; shortest real RU text=",min_real_length)
	assert(Bio.describe({"id":"npc_9000999"},"ru")["kind"]=="FICTION")
	assert(Bio.describe({"id":"npc_alt_0000_1"},"en")["kind"]=="PRIVATE")
	print("LORE COVERAGE: ",factual_count," verified, ",reference_count," reference, ",fictional_ru.size()," distinct fictional")
	print("PASS: verified and fictional biography separation, alias privacy, optional facepack fallback")
	quit()
