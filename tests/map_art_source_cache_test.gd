extends SceneTree

# Component-only, no roster, game scene, or world generation.
const Art = preload("res://scripts/visual_assets.gd")

func _initialize() -> void:
	Art.clear_cache()
	for map in ["MIRAGE","ANCIENT"]:
		var path: String = Art.MAP_PHOTOS[map]
		# Either order covers the visible map list and decorative lobby card.
		var from_list := Art.map_art(map)
		assert(from_list!=null and from_list.get_size()==Vector2(1920,1080))
		var before := Art.cache_metrics()
		if from_list is ImageTexture:
			assert(not from_list.get_image().has_mipmaps())
			assert(before.estimated_bytes==1920*1080*4)
		assert(Art.optional_webp(path,"INFERNO")==from_list)
		assert(Art.cache_metrics()==before)
		Art.clear_cache()
		var from_card := Art.optional_webp(path,"INFERNO")
		assert(from_card!=null and from_card.get_size()==from_list.get_size())
		assert(Art.map_art(map)==from_card and Art.cache_metrics()==before)
		var image := from_card.get_image()
		var prior := from_list.get_image()
		assert(image!=null and prior!=null and not image.is_empty() and not prior.is_empty())
		assert(image.get_format()==prior.get_format() and image.has_mipmaps()==prior.has_mipmaps())
		assert(image.get_data()==prior.get_data())
		Art.clear_cache()
		if FileAccess.file_exists(path):
			var decoded:=Art.decode_map_photo(path)
			assert(decoded!=null)
			Art.warm_map_photo(path,decoded)
			var warmed:=Art.map_art(map)
			assert(warmed.get_image().get_data()==prior.get_data())
			assert(Art.cache_metrics()==before)
			Art.warm_map_photo(path,decoded)
			Art.warm_imported_map(path,from_card)
			assert(Art.map_art(map)==warmed)
			Art.clear_cache()
		Art.warm_imported_map(path,from_list)
		assert(Art.map_art(map)==from_list and Art.cache_metrics()==before)
		Art.clear_cache()
	var fallback := Art.optional_webp("res://assets/maps/__missing_probe.webp","MIRAGE")
	assert(fallback==Art.map_art("MIRAGE"))
	Art.clear_cache()
	assert(int(Art.cache_metrics()["estimated_bytes"])==0 and int(Art.cache_metrics()["entries"])==0)
	print("PASS: one texture per bundled map photograph across card and map-list paths; fallbacks and pixels unchanged")
	quit(0)
