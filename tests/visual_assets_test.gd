extends SceneTree

const Art = preload("res://scripts/visual_assets.gd")
const VisualKit = preload("res://scripts/ui_visuals.gd")
const Studio = preload("res://scripts/studio_art.gd")
const SiteArt = preload("res://scripts/browser_site_art.gd")
const MailUI = preload("res://scripts/player_mail_ui.gd")
const Cache = preload("res://scripts/texture_cache.gd")
const Profiles = preload("res://scripts/player_profile.gd")
const Data = preload("res://scripts/game_data.gd")
const World = preload("res://scripts/faceit_world.gd")

func _initialize() -> void:
	var studio_hashes := {}
	for key in Studio.SHAPE:
		var picture := Studio.texture(key)
		assert(picture!=null and picture.get_size()==Vector2(288,156),key)
		assert(Studio.texture(key)==picture)
		var digest := picture.get_image().get_data().hex_encode().sha256_text()
		assert(not studio_hashes.has(digest),key)
		studio_hashes[digest]=true
	assert(studio_hashes.size()==9)
	print("PASS: nine original studio illustrations and fixed texture cache")
	var drill_hashes := {}
	for kind in VisualKit.TINTS:
		var artwork := VisualKit.texture(kind)
		assert(artwork != null and artwork.get_size()==Vector2(480,180))
		assert(VisualKit.texture(kind)==artwork)
		if kind in ["AIM","UTILITY","MOVEMENT","GAME SENSE","CLUTCH","TEAM PLAY"]:
			var digest := artwork.get_image().get_data().hex_encode().sha256_text()
			assert(not drill_hashes.has(digest),"Duplicate training artwork")
			drill_hashes[digest]=true
	assert(drill_hashes.size()==6)
	var fallback := VisualKit.texture("custom_category_0")
	for i in range(300):
		assert(VisualKit.texture("custom_category_%d"%i)==fallback,"Identical fallback art should share one texture")
	assert(int(VisualKit._textures.metrics()["entries"])<=Cache.MAX_ENTRIES)
	assert(int(VisualKit._textures.metrics()["estimated_bytes"])<=Cache.MAX_BYTES)
	print("PASS: six unique training illustrations and cached career artwork")
	# Career Home also draws the reserved Twitch tile. Require each known
	# site by ID as well as a unique, cached drawing for the entire set.
	const SITE_IDS := ["home","faceit","aim","cybershoke","cs-updates","messages","mail","team","market","skins","darknet","scene","settings","twitch","scrims","case-rush","pc-store","housing"]
	assert(SiteArt.SHAPES.size()==SITE_IDS.size() and SiteArt.SHAPES.has_all(SITE_IDS))
	var site_hashes := {}
	for site in SiteArt.SHAPES:
		var icon := SiteArt.icon(site)
		assert(icon!=null and icon.get_size()==Vector2(24,24))
		assert(icon==SiteArt.icon(site))
		var digest := icon.get_image().get_data().hex_encode().sha256_text()
		assert(not site_hashes.has(digest),"Duplicate site artwork")
		site_hashes[digest]=true
	assert(site_hashes.size()==SITE_IDS.size())
	var mail_hashes := {}
	for category in ["contract","network","medical","reward","message"]:
		var icon := MailUI.letter_icon(category)
		assert(icon!=null and icon.get_size()==Vector2(32,32))
		assert(icon==MailUI.letter_icon(category))
		var digest := icon.get_image().get_data().hex_encode().sha256_text()
		assert(not mail_hashes.has(digest),"Duplicate mail artwork")
		mail_hashes[digest]=true
	print("PASS: %d site badges and five mail category icons"%SITE_IDS.size())
	var c := Data.fresh_career()
	World.ensure_world(c)
	var a := Art.avatar("npc_0000")
	var b := Art.avatar("npc_0001")
	assert(a != null and b != null)
	assert(a == Art.avatar("npc_0000"))
	assert(a.get_image().get_data() != b.get_image().get_data())
	var avatar_images := {}
	for i in range(1000):
		var texture := Art.avatar("npc_%04d" % i)
		assert(texture != null)
		var digest := texture.get_image().get_data().hex_encode().sha256_text()
		assert(not avatar_images.has(digest),"Duplicate NPC avatar")
		avatar_images[digest] = true
	assert(Art.faceit_banner()!=null)
	var variants := {}
	for i in range(30):
		var variant := Art.avatar("you:test:main",i)
		var digest := variant.get_image().get_data().hex_encode().sha256_text()
		assert(not variants.has(digest))
		variants[digest] = true
	var images := {}
	for map_name in Art.MAPS:
		var tex := Art.map_art(map_name)
		assert(tex != null and tex.get_width() == 1920 and tex.get_height() == 1080, "Expected a real bundled CS2 map capture")
		var data := tex.get_image().get_data()
		assert(not images.has(hash(data)))
		images[hash(data)] = true
	for division in Data.scene_rosters():
		for team in division["teams"]:
			assert(Art.logo(team["tag"]) != null)
			for nickname in team["players"]:
				assert(not Profiles.find(c, "", nickname).is_empty())
	var p := Profiles.find(c, "npc_0000")
	assert(int(p["rank"]) > 0 and p["player"]["id"] == "npc_0000" and p["player"]["name"] == World.profile(c,"npc_0000")["name"])
	assert(Profiles.find(c, "you")["player"]["name"] == "ROOKIE")
	assert(Profiles.find(c, "missing").is_empty())
	assert(int(Art.cache_metrics()["estimated_bytes"])<=Cache.MAX_BYTES)
	assert(int(Art.cache_metrics()["entries"])<=Cache.MAX_ENTRIES)
	_cache_regression()
	Art.clear_cache()
	assert(int(Art.cache_metrics()["estimated_bytes"])==0)
	print("PASS: deterministic male portraits, team logos, map artwork and persistent player profiles.")
	quit()

func _cache_regression() -> void:
	var cache := Cache.new()
	var image := Image.create_empty(1024,1024,false,Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	var hot := ImageTexture.create_from_image(image)
	cache.store("hot",hot)
	for i in range(48):
		var texture := ImageTexture.create_from_image(image)
		cache.store("cold%d"%i,texture)
		assert(cache.lookup("hot")==hot)
		assert(int(cache.metrics()["estimated_bytes"])<=Cache.MAX_BYTES)
	cache.clear()
	var small := ImageTexture.create_from_image(Image.create_empty(8,8,false,Image.FORMAT_RGBA8))
	cache.store("hot",small)
	for i in range(501):
		cache.store("cold%d"%i,small)
		assert(cache.lookup("hot")==small)
	assert(int(cache.metrics()["entries"])==Cache.MAX_ENTRIES)
	assert(cache.lookup("cold0")==null)
	var bytes := int(cache.metrics()["estimated_bytes"])
	cache.store("hot",small)
	assert(int(cache.metrics()["estimated_bytes"])==bytes)
	cache.clear()
	assert(int(cache.metrics()["estimated_bytes"])==0)
	print("PASS: bounded texture cache and hot-resource retention")
