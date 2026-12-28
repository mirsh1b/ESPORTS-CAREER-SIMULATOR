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
	var deadline:=Time.get_ticks_msec()+15000
	while is_instance_valid(job) and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not is_instance_valid(job))
	var photos:=Art.cache_metrics()
	var inventory:=Loadout.cache_metrics()
	assert(photos.entries==Art.MAP_PHOTOS.size() and photos.estimated_bytes<=photos.limit_bytes)
	for name in Art.MAP_PHOTOS:
		assert(Art.has_map_photo(Art.MAP_PHOTOS[name]))
		assert(Art.map_art(name)!=null)
	for weapon in Loadout.FILES:
		assert(Loadout.icon(weapon)!=null)
	assert(Loadout.cache_metrics()==inventory and Art.cache_metrics()==photos)
	host.free()
	Art.clear_cache()
	Loadout.clear_cache()
	print("PASS: cancelled decode, complete map and weapon caches, no extra allocations on first lookup")
	quit()
