extends SceneTree

const Warmup=preload("res://scripts/career_ui/site_art_warmup.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Loadout=preload("res://scripts/dm_loadout_art.gd")

class Host extends Node:
	var startup_complete:=false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var host:=Host.new()
	root.add_child(host)
	Art.clear_cache()
	Loadout.clear_cache()
	# Leaving during the first decode must release its request and publish nothing.
	var dropped:=Warmup.new()
	host.add_child(dropped)
	dropped._process(0.0)
	dropped.free()
	assert(Art.cache_metrics().entries==0)
	var job:=Warmup.new()
	host.add_child(job)
	job._process(0.0)
	var first:=Warmup.map_texture(host,"mirage") as AtlasTexture
	assert(first!=null and first.atlas==null and Art.cache_metrics().entries==0)
	assert(first==Warmup.map_texture(host,"MIRAGE"))
	var next:=Warmup.map_texture(host,"NUKE") as AtlasTexture
	assert(next!=null and next!=first)
	var deadline:=Time.get_ticks_msec()+15000
	while is_instance_valid(job) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not is_instance_valid(job))
	assert(first.atlas==Art.map_art("MIRAGE") and first.get_size()==first.atlas.get_size())
	assert(next.atlas==Art.map_art("NUKE"))
	assert(Warmup.map_texture(host,"NUKE")==next.atlas)
	assert(not host.has_meta(Warmup.JOB))
	print("PASS: shared in-flight and queued map requests during startup")
	var photos:=Art.cache_metrics()
	var inventory:=Loadout.cache_metrics()
	assert(photos.entries==Art.MAP_PHOTOS.size() and photos.estimated_bytes<=photos.limit_bytes)
	for name in Art.MAP_PHOTOS:
		assert(Art.has_map_photo(Art.MAP_PHOTOS[name]))
		assert(Art.map_art(name)!=null)
	for weapon in Loadout.FILES:
		assert(Loadout.icon(weapon)!=null)
	assert(Loadout.cache_metrics()==inventory and Art.cache_metrics()==photos)
	# A cold click after warmup should request only the visible photo.
	Art.clear_cache()
	var cold:=Warmup.map_texture(host,"INFERNO") as AtlasTexture
	assert(cold!=null and cold.atlas==null and Art.cache_metrics().entries==0)
	assert(cold==Warmup.map_texture(host,"INFERNO"))
	deadline=Time.get_ticks_msec()+15000
	while host.has_meta(Warmup.JOB) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not host.has_meta(Warmup.JOB) and Art.cache_metrics().entries==1)
	assert(cold.atlas==Art.map_art("INFERNO") and cold.get_size()==cold.atlas.get_size())
	print("PASS: cold cache miss populated once after the click")
	Art.clear_cache()
	var inspector=preload("res://scripts/skin_market_ui/inspector.gd")
	assert(inspector._skin_path("__missing_probe__").is_empty())
	var photos_loaded:=0
	var previews: Dictionary={}
	for file in ResourceLoader.list_directory("res://assets/skins/"):
		if not file.ends_with(".png"): continue
		var path: String=inspector._skin_path(file.get_basename())
		assert(path=="res://assets/skins/"+file)
		previews[path]=Warmup.skin_texture(host,path)
		assert(previews[path]==Warmup.skin_texture(host,path))
		photos_loaded+=1
		if photos_loaded==3: break
	assert(photos_loaded==3 and Art.cache_metrics().entries==0)
	var other:=Warmup.map_texture(host,"ANCIENT") as AtlasTexture
	deadline=Time.get_ticks_msec()+15000
	while host.has_meta(Warmup.JOB) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not host.has_meta(Warmup.JOB) and Art.cache_metrics().entries==4)
	assert(other.atlas==Art.map_art("ANCIENT"))
	for path in previews:
		var photo:=previews[path] as AtlasTexture
		assert(photo.atlas!=null and photo.atlas==Warmup.skin_texture(host,path))
		var pixels:=photo.atlas.get_image()
		assert(photo.get_size()==photo.atlas.get_size() and pixels.has_mipmaps())
		var original: Image=load(path).get_image()
		assert(original.generate_mipmaps()==OK and pixels.get_data()==original.get_data())
	print("PASS: mixed skin and map queue, original mipmapped previews, no duplicate imports")
	host.free()
	Art.clear_cache()
	Loadout.clear_cache()
	print("PASS: cancelled decode, complete map and weapon caches, no extra allocations on first lookup")
	quit()
