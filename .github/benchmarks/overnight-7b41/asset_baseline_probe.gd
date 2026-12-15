extends SceneTree

# Read-only component probe: no game scene, saves, world ticks or renderer.
const Weapons = preload("res://scripts/dm_loadout_art.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TextureCache = preload("res://scripts/texture_cache.gd")
const Keys := ["AK-47","M4A1-S","M4A4","AWP","Desert Eagle","USP-S","Glock-18"]

var errors: Array[String] = []
var readback_unavailable := 0

func _initialize() -> void:
	call_deferred("_run")

func _rss() -> Dictionary:
	var result := {}
	var status := FileAccess.open("/proc/self/status",FileAccess.READ)
	if status==null: return result
	for _index in range(128):
		var line := status.get_line()
		if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
			result[line.get_slice(":",0)]=int(line.get_slice(":",1).strip_edges().get_slice(" ",0))*1024
		if status.eof_reached(): break
	return result

func _memory() -> Dictionary:
	return {"process":_rss(),"engine_static":int(OS.get_static_memory_usage()),"weapons":Weapons.cache_metrics(),"avatar_card":Art.cache_metrics()}

func _shape(texture: Texture2D) -> String:
	return "%dx%d"%[texture.get_width(),texture.get_height()] if texture!=null else ""

func _digest(image: Image) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(image.get_data())
	return digest.finish().hex_encode()

func _texture_signature(texture: Texture2D) -> Dictionary:
	if texture==null: return {"dimensions":""}
	var shape := _shape(texture)
	var image := texture.get_image()
	if image==null or image.is_empty():
		readback_unavailable+=1
		return {"dimensions":shape,"readback":false}
	if image.is_compressed() and image.decompress()!=OK:
		readback_unavailable+=1
		return {"dimensions":shape,"readback":false}
	return {"dimensions":shape,"readback":true,"pixels_sha256":_digest(image),"format":int(image.get_format()),"mipmaps":image.has_mipmaps(),"alpha":int(image.detect_alpha())}

func _batch(phase: String, keys: Array, get_texture: Callable, repetitions: int, shape: String="") -> Dictionary:
	var textures: Dictionary = {}
	var times: Array[int] = []
	var memory_before := _memory()
	for _repeat in range(repetitions):
		for key: String in keys:
			var t := Time.get_ticks_usec()
			var value: Texture2D = get_texture.call(key)
			times.append(Time.get_ticks_usec()-t)
			textures[key]=value
			if value==null or (not shape.is_empty() and _shape(value)!=shape):
				errors.append("%s %s shape %s (wanted %s)"%[phase,key,_shape(value),shape])
	var memory_after := _memory()
	var signatures := {}
	for key in textures:
		signatures[key]=_texture_signature(textures[key])
	print("ASSET_PHASE ",JSON.stringify({"phase":phase,"samples_us":times,"requests":times.size(),"memory_before":memory_before,"memory_after":memory_after,"textures":signatures}))
	return textures

func _reference_import(weapon: String) -> void:
	var path := str(Weapons.FILES[weapon])
	if not ResourceLoader.exists(path,"Texture2D"):
		errors.append("No imported weapon: "+path)
		return
	var t := Time.get_ticks_usec()
	var source := ResourceLoader.load(path,"Texture2D",ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
	var import_us := Time.get_ticks_usec()-t
	if source==null:
		errors.append("Failed imported weapon: "+path)
		return
	t=Time.get_ticks_usec()
	var image := source.get_image()
	var read_us := Time.get_ticks_usec()-t
	if image==null or image.is_empty() or (image.is_compressed() and image.decompress()!=OK):
		readback_unavailable+=1
		print("ASSET_IMPORT ",JSON.stringify({"weapon":weapon,"import_api_us":import_us,"read_image_api_us":read_us,"readback":false}))
		return
	var used := image.get_used_rect()
	var bounds := used.grow(8).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var crop := image.get_region(bounds)
	var art := Weapons.texture(weapon)
	var match_signature := _texture_signature(art)
	var same_crop := str(match_signature.get("pixels_sha256",""))==_digest(crop)
	if bool(match_signature.get("readback",false)) and (not same_crop or int(match_signature["format"])!=int(crop.get_format())):
		errors.append("Unexpected full-size crop: "+weapon)
	print("ASSET_IMPORT ",JSON.stringify({"weapon":weapon,"file_sha256":FileAccess.get_sha256(path),"import_api_us":import_us,"read_image_api_us":read_us,"readback":true,"used_rect":str(used),"source_dimensions":_shape(source),"crop_sha256":_digest(crop),"full_size_crop_exact":same_crop}))

func _run() -> void:
	var v := Engine.get_version_info()
	print("ASSET_BEGIN ",JSON.stringify({"godot":v["string"],"driver":DisplayServer.get_name(),"logical_processors":OS.get_processor_count(),"revision":FileAccess.get_file_as_string("res://baseline_revision.txt").strip_edges(),"memory":_memory()}))
	if DisplayServer.get_name()!="headless":
		push_error("Asset probe must remain headless")
		quit(2)
		return
	for weapon in Keys:
		if not ResourceLoader.exists(Weapons.FILES[weapon],"Texture2D"):
			errors.append("Required .ctex import missing: "+str(Weapons.FILES[weapon]))
	if not errors.is_empty():
		push_error("; ".join(errors))
		quit(2)
		return
	var score := func(key: String) -> Texture2D: return Weapons.scoreboard_icon(key)
	var menu := func(key: String) -> Texture2D: return Weapons.icon(key)
	var inventory := func(key: String) -> Texture2D: return Weapons.texture(key)
	Weapons.clear_cache()
	_batch("dm_score_cold",Keys,score,1,"64x28")
	_batch("dm_score_warm",Keys,score,8,"64x28")
	_batch("dm_popup_after_score",Keys,menu,1,"56x28")
	_batch("dm_full_after_score",Keys,inventory,1)
	Weapons.clear_cache()
	_batch("dm_full_cold",Keys,inventory,1)
	_batch("dm_score_after_full",Keys,score,1,"64x28")
	var fallback := _batch("dm_unknown_fallback",["No registered synthetic weapon"],inventory,1,"240x104")
	if fallback.size()!=1 or Weapons.scoreboard_icon("No registered synthetic weapon")!=null:
		errors.append("Unexpected unregistered weapon behavior")
	for weapon in Keys:
		_reference_import(weapon)
	Weapons.clear_cache()
	print("ASSET_CLEAR ",JSON.stringify({"phase":"after_dm","memory":_memory()}))
	Art.clear_cache()
	var avatars := func(key: String) -> Texture2D: return Art.portrait(key)
	var avatar_ids := ["npc_0299","npc_0815","npc_900151","npc_900351","npc_0915","npc_alt_bench_01","npc_alt_bench_02"]
	for i in range(16): avatar_ids.append("npc_%04d"%i)
	_batch("portrait_cold",avatar_ids,avatars,1)
	_batch("portrait_warm",avatar_ids,avatars,5)
	var art := func(key: String) -> Texture2D: return Art.map_art(key)
	var optional := func(key: String) -> Texture2D: return Art.optional_webp(Art.MAP_PHOTOS[key],key)
	_batch("map_cold",["MIRAGE","ANCIENT","INFERNO"],art,1,"1920x1080")
	_batch("map_optional_after_art",["MIRAGE","ANCIENT"],optional,1,"1920x1080")
	_batch("map_warm",["MIRAGE","ANCIENT","INFERNO"],art,5,"1920x1080")
	Art.clear_cache()
	# Record whether same-object alias keys displace another actual texture.
	var cache := TextureCache.new(4,3500)
	var a := ImageTexture.create_from_image(Image.create_empty(16,16,false,Image.FORMAT_RGBA8))
	var b := ImageTexture.create_from_image(Image.create_empty(16,16,false,Image.FORMAT_RGBA8))
	var a_weight := TextureCache.estimate(a)
	cache.store("independent",b)
	cache.store("same:1",a)
	cache.store("same:2",a)
	var shared := {"per_texture":a_weight,"three_keys_two_objects":cache.metrics(),"independent_retained":cache.lookup("independent")==b}
	cache.clear()
	print("ASSET_LRU ",JSON.stringify(shared))
	if not errors.is_empty():
		for err in errors: push_error(err)
		quit(1)
		return
	print("ASSET_PROBE_COMPLETE ",JSON.stringify({"readback_unavailable":readback_unavailable,"memory":_memory()}))
	quit(0)
